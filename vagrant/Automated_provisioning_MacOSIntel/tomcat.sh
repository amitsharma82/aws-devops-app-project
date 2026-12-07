#!/bin/bash
set -euo pipefail

trap 'rm -f /tmp/vprofile.env /tmp/SetApplicationPassword.java /tmp/SetApplicationPassword.class' EXIT
if [ -f /tmp/vprofile.env ]; then
    chmod 600 /tmp/vprofile.env
    set -a
    . /tmp/vprofile.env
    set +a
fi

: "${DB_USERNAME:?Set DB_USERNAME in .env}"
: "${DB_PASSWORD:?Set DB_PASSWORD in .env}"
: "${RABBITMQ_USERNAME:?Set RABBITMQ_USERNAME in .env}"
: "${RABBITMQ_PASSWORD:?Set RABBITMQ_PASSWORD in .env}"
: "${SPRING_SECURITY_USER_NAME:?Set SPRING_SECURITY_USER_NAME in .env}"
: "${SPRING_SECURITY_USER_PASSWORD:?Set SPRING_SECURITY_USER_PASSWORD in .env}"

wait_for_application() {
    local url="$1"
    for attempt in {1..60}; do
        if curl --silent --fail --max-time 5 "$url" >/dev/null; then
            return 0
        fi
        sleep 2
    done

    echo "Application did not become ready at $url" >&2
    systemctl status tomcat --no-pager >&2 || true
    journalctl -u tomcat -n 50 --no-pager >&2 || true
    return 1
}

TOMURL="https://archive.apache.org/dist/tomcat/tomcat-10/v10.1.26/bin/apache-tomcat-10.1.26.tar.gz"
dnf -y install java-17-openjdk java-17-openjdk-devel
dnf install curl git wget rsync unzip zip -y
cd /tmp/
wget $TOMURL -O tomcatbin.tar.gz
EXTOUT=`tar xzvf tomcatbin.tar.gz`
TOMDIR=`echo $EXTOUT | cut -d '/' -f1`
id -u tomcat >/dev/null 2>&1 || useradd --shell /sbin/nologin tomcat
rsync -avzh /tmp/$TOMDIR/ /usr/local/tomcat/
chown -R tomcat.tomcat /usr/local/tomcat

systemctl enable NetworkManager-wait-online.service
rm -rf /etc/systemd/system/tomcat.service

cat <<EOT>> /etc/systemd/system/tomcat.service
[Unit]
Description=Tomcat
Wants=network-online.target
After=network-online.target

[Service]

User=tomcat
Group=tomcat
EnvironmentFile=/etc/vprofile.env

WorkingDirectory=/usr/local/tomcat

#Environment=JRE_HOME=/usr/lib/jvm/jre
Environment=JAVA_HOME=/usr/lib/jvm/jre

Environment=CATALINA_HOME=/usr/local/tomcat
Environment=CATALINE_BASE=/usr/local/tomcat

ExecStart=/usr/local/tomcat/bin/catalina.sh run
ExecStop=/usr/local/tomcat/bin/shutdown.sh


RestartSec=10
Restart=always

[Install]
WantedBy=multi-user.target

EOT

cat > /etc/vprofile.env <<EOT
DB_USERNAME=$DB_USERNAME
DB_PASSWORD=$DB_PASSWORD
RABBITMQ_USERNAME=$RABBITMQ_USERNAME
RABBITMQ_PASSWORD=$RABBITMQ_PASSWORD
SPRING_SECURITY_USER_NAME=$SPRING_SECURITY_USER_NAME
SPRING_SECURITY_USER_PASSWORD=$SPRING_SECURITY_USER_PASSWORD
EOT
chmod 600 /etc/vprofile.env

systemctl daemon-reload
systemctl start tomcat
systemctl enable tomcat
cd /tmp/
wget https://archive.apache.org/dist/maven/maven-3/3.9.9/binaries/apache-maven-3.9.9-bin.zip
unzip -oq apache-maven-3.9.9-bin.zip
cp -r apache-maven-3.9.9 /usr/local/maven3.9
export MAVEN_OPTS="-Xmx512m"

rm -rf /tmp/vprofile-project
git clone -b local https://github.com/hkhcoder/vprofile-project.git
cd vprofile-project
sed -i \
    -e 's/^jdbc.username=.*/jdbc.username=${DB_USERNAME}/' \
    -e 's/^jdbc.password=.*/jdbc.password=${DB_PASSWORD}/' \
    -e 's/^rabbitmq.username=.*/rabbitmq.username=${RABBITMQ_USERNAME}/' \
    -e 's/^rabbitmq.password=.*/rabbitmq.password=${RABBITMQ_PASSWORD}/' \
    src/main/resources/application.properties
/usr/local/maven3.9/bin/mvn install
systemctl stop tomcat
sleep 20
rm -rf /usr/local/tomcat/webapps/ROOT*
cp target/vprofile-v2.war /usr/local/tomcat/webapps/ROOT.war
systemctl start tomcat
wait_for_application "http://127.0.0.1:8080/"
cat > /tmp/SetApplicationPassword.java <<'JAVA'
import java.sql.DriverManager;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

public class SetApplicationPassword {
    public static void main(String[] args) throws Exception {
        String username = System.getenv("SPRING_SECURITY_USER_NAME");
        String password = System.getenv("SPRING_SECURITY_USER_PASSWORD");
        if (username == null || password == null) {
            throw new IllegalStateException("Application login credentials are missing");
        }

        try (var connection = DriverManager.getConnection(
                "jdbc:mysql://db01:3306/accounts?useUnicode=true&characterEncoding=UTF-8&zeroDateTimeBehavior=convertToNull",
                System.getenv("DB_USERNAME"), System.getenv("DB_PASSWORD"));
             var statement = connection.prepareStatement(
                "UPDATE `user` SET password = ? WHERE username = ?")) {
            statement.setString(1, new BCryptPasswordEncoder(11).encode(password));
            statement.setString(2, username);
            int updated = statement.executeUpdate();
            if (updated != 1) {
                throw new IllegalStateException("Expected one seeded login account; updated " + updated);
            }
        }

        System.out.println("Configured application login for " + username);
    }
}
JAVA
javac -cp '/usr/local/tomcat/webapps/ROOT/WEB-INF/lib/*' /tmp/SetApplicationPassword.java
java -cp '/tmp:/usr/local/tomcat/webapps/ROOT/WEB-INF/lib/*' SetApplicationPassword
systemctl enable --now firewalld
firewall-cmd --permanent --zone=public --add-service=ssh
firewall-cmd --permanent --zone=public --add-rich-rule='rule family="ipv4" source address="192.168.56.0/24" port protocol="tcp" port="8080" accept'
firewall-cmd --reload
#cp /vagrant/application.properties /usr/local/tomcat/webapps/ROOT/WEB-INF/classes/application.properties
systemctl restart tomcat
wait_for_application "http://127.0.0.1:8080/"
