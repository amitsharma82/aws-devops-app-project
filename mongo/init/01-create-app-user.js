// Runs once, when the MongoDB container starts with an empty data volume.
// Creates the Node API's own user, limited to read/write on the epoc
// database, so the API never connects as the MongoDB root user.
// The credentials come from the mongo service's environment in
// docker-compose.yml.

const user = process.env.MONGO_APP_USER;
const pwd = process.env.MONGO_APP_PASSWORD;

if (!user || !pwd) {
  throw new Error("MONGO_APP_USER and MONGO_APP_PASSWORD must be set");
}

db.getSiblingDB("epoc").createUser({
  user,
  pwd,
  roles: [{ role: "readWrite", db: "epoc" }]
});

print(`Created MongoDB user ${user} with readWrite on epoc`);
