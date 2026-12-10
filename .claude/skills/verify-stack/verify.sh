#!/usr/bin/env bash
# End-to-end check of the E-Mart compose stack, through the gateway.
#
# Usage (from the repo root):
#   .claude/skills/verify-stack/verify.sh               # check the running stack
#   .claude/skills/verify-stack/verify.sh --up          # build and start it first
#   .claude/skills/verify-stack/verify.sh --persistence # also restart the stack (down/up)
#                                                       # and check data survived
#
# Creates a test user and a test admin (promoted in MongoDB), a product, an
# order and a book, and deletes all of them again at the end (users and orders
# directly in MongoDB, since the API cannot delete them). Exit code is the
# number of failed checks (0 = all passed).

set -u
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

UP=0; PERSIST=0
for a in "$@"; do
  case "$a" in
    --up) UP=1 ;;
    --persistence) PERSIST=1 ;;
    *) echo "unknown option: $a" >&2; exit 64 ;;
  esac
done

PORT=$(grep -E '^GATEWAY_PORT=' .env 2>/dev/null | cut -d= -f2); PORT=${PORT:-80}
if [ "$PORT" = 80 ]; then BASE="http://localhost"; else BASE="http://localhost:$PORT"; fi
SERVICES="gateway ui emart-api books-api mongo mysql"
APP_SERVICES="gateway ui emart-api books-api"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0

ok()   { PASS=$((PASS+1)); printf '  \033[32mPASS\033[0m %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  \033[31mFAIL\033[0m %s\n' "$1"; }
expect() { # name expected actual
  if [ "$2" = "$3" ]; then ok "$1 ($3)"; else bad "$1 (expected $2, got $3)"; fi
}
section() { printf '\n\033[1m%s\033[0m\n' "$1"; }
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
dc() { docker compose exec -T "$@"; }

wait_healthy() {
  for _ in $(seq 1 60); do
    n=0
    for s in $SERVICES; do
      st=$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q "$s" 2>/dev/null)" 2>/dev/null)
      [ "$st" = healthy ] && n=$((n+1))
    done
    [ "$n" -eq 6 ] && return 0
    sleep 3
  done
  return 1
}

# POST to /api/user/<path>. The gateway allows 10 requests a minute there
# (burst 10), so back-to-back runs can hit 429: wait for a slot and retry
# instead of failing checks on a healthy stack.
auth_post() { # path json outfile -> http code
  local rc
  for _ in $(seq 1 12); do
    rc=$(curl -s -o "$3" -w '%{http_code}' -X POST "$BASE/api/user/$1" -H 'Content-Type: application/json' -d "$2")
    [ "$rc" = 429 ] || break
    sleep 7
  done
  echo "$rc"
}

login() { # email password -> token
  auth_post login "{\"email\":\"$1\",\"password\":\"$2\"}" "$TMP/login.json" >/dev/null
  jq -r '.token // empty' "$TMP/login.json"
}

# ---------------------------------------------------------------- startup
section "1. Containers"
if [ "$UP" = 1 ]; then docker compose up -d --build >/dev/null 2>&1; fi
if wait_healthy; then ok "all 6 containers healthy"; else
  bad "not all containers healthy within 3 minutes"
  docker compose ps --format '    {{.Service}}: {{.Status}}'
  echo; echo "Stopping early: fix startup first (docker compose logs <service>)."; exit 1
fi
restarts=$(for s in $SERVICES; do docker inspect -f '{{.RestartCount}}' "$(docker compose ps -q "$s")"; done | paste -sd+ - | bc)
expect "no container restarts" 0 "$restarts"

# ---------------------------------------------------------------- gateway + UI
section "2. Gateway and UI"
expect "GET /" 200 "$(code "$BASE/")"
expect "GET /dashboard (SPA fallback)" 200 "$(code "$BASE/dashboard")"
expect "GET /healthz" 200 "$(code "$BASE/healthz")"
ct=$(curl -s -o /dev/null -w '%{content_type}' "$BASE/health/ready")
case "$ct" in text/html*) ok "API /health/ready not exposed through gateway (served UI page)";;
  *) bad "API /health/ready reachable through gateway (content-type $ct)";; esac

# ---------------------------------------------------------------- Node + MongoDB
section "3. Node API + MongoDB"
TS=$(date +%s); EMAIL="verify-$TS@example.test"; AEMAIL="verify-admin-$TS@example.test"
# Random per run, never printed, so leftover test users have no guessable password.
PW="Vs-$(openssl rand -hex 16)"
register() { # email -> http code
  local card; card=$(printf '%09d' $(( $(od -An -N4 -tu4 /dev/urandom) % 1000000000 )))
  auth_post register "{\"cardId\":\"$card\",\"fname\":\"Verify\",\"lname\":\"Stack\",\"email\":\"$1\",\"password\":\"$PW\",\"password2\":\"$PW\",\"city\":\"Test\",\"street\":\"Test street\"}" "$TMP/register.json"
}
# Runs JavaScript against the epoc database as the MongoDB root user. The
# credentials come from the mongo container's own environment, not from .env.
mongo_eval() {
  dc mongo sh -c 'mongosh --quiet -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin epoc --eval "$1"' _ "$1"
}
rc=$(register "$EMAIL")
if [ "$rc" = 201 ]; then ok "register (201)"; else bad "register (expected 201, got $rc: $(head -c 200 "$TMP/register.json"))"; fi
UID1=$(jq -r '.user._id // empty' "$TMP/register.json")
jq -e '.user | has("password") | not' "$TMP/register.json" >/dev/null && ok "register response has no password hash" || bad "register response leaks password"
TOKEN=$(login "$EMAIL" "$PW")
if [ -n "$TOKEN" ]; then ok "login returns a JWT"; else bad "login returned no token"; fi
expect "products without token" 401 "$(code "$BASE/api/shop/products")"
expect "products with token" 200 "$(code -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/products")"

# A second user, promoted to admin directly in MongoDB (there is no API for it).
rc=$(register "$AEMAIL")
AUID=$(jq -r '.user._id // empty' "$TMP/register.json")
if [ "$rc" = 201 ] && mongo_eval "db.users.updateOne({email: '$AEMAIL'}, {\$set: {role: 1}})" >/dev/null; then
  ok "admin test user created"; else bad "could not create admin test user ($rc)"; fi
ATOKEN=$(login "$AEMAIL" "$PW")

# Smallest valid PNG (1x1), so the upload passes multer's MIME check.
printf '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89\x00\x00\x00\rIDATx\x9cc\xf8\x0f\x00\x00\x01\x01\x00\x05\x18\xd8N\x00\x00\x00\x00IEND\xaeB`\x82' > "$TMP/verify.png"
create_product() { # token name [extra curl args] -> writes $TMP/product.json, prints http code
  local t=$1 n=$2; shift 2
  curl -s -o "$TMP/product.json" -w '%{http_code}' -X POST "$BASE/api/shop/" -H "Authorization: Bearer $t" "$@" \
    --form-string "prod_name=$n" --form-string "price=1" --form-string "category=VerifyStack" \
    -F "imageUrl=@$TMP/verify.png;type=image/png"
}
# The Host header must not end up in stored URLs (it once did).
rc=$(create_product "$ATOKEN" "VerifyStack-$TS" -H "Host: attacker.example")
PID=$(jq -r '.product._id // empty' "$TMP/product.json"); IMG=$(jq -r '.product.imageUrl // empty' "$TMP/product.json")
if [ -n "$PID" ]; then ok "admin creates product with image upload"; else bad "create product ($rc): $(head -c 200 "$TMP/product.json")"; fi
case "$IMG" in /images/*) ok "image URL is a path, Host header ignored ($IMG)";;
  *) bad "image URL wrong: '$IMG' (expected /images/...)";; esac
[ -n "$IMG" ] && expect "image served through gateway" 200 "$(code "$BASE$IMG")"

# ---------------------------------------------------------------- access control
section "4. Access control (security review fixes)"
expect "normal user cannot create product" 403 "$(create_product "$TOKEN" "VerifyStack-u-$TS")"
expect "normal user cannot delete product" 403 "$(code -X DELETE -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/$PID")"
expect "normal user cannot create category" 403 \
  "$(code -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"cat_name":"VerifyCat"}' "$BASE/api/shop/category")"
expect "product name with HTML rejected" 400 "$(create_product "$ATOKEN" "<svg/onload=alert(1)>")"
expect "add to own cart" 200 "$(code -X PUT -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"quantity":1}' "$BASE/api/shop/cart/$UID1/$PID")"
expect "add to another user's cart" 403 "$(code -X PUT -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"quantity":1}' "$BASE/api/shop/cart/$AUID/$PID")"
expect "read another user's orders" 403 "$(code -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/orders/$AUID")"
expect "empty another user's cart" 403 "$(code -X PUT -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/empty-cart/$AUID")"
expect "order as another user" 403 "$(code -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{}' "$BASE/api/shop/orders/$AUID")"
# Code review fixes
for q in -5 0 1.5 '"abc"' 101; do
  expect "cart quantity $q rejected" 400 \
    "$(code -X PUT -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d "{\"quantity\":$q}" "$BASE/api/shop/cart/$UID1/$PID")"
done
expect "start order with empty cart answers at once" 400 \
  "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 -X PUT -H "Authorization: Bearer $ATOKEN" "$BASE/api/shop/orders/$AUID")"
edit_product() { # extra curl args -> http code
  code -X PUT -H "Authorization: Bearer $ATOKEN" "$BASE/api/shop/$PID" --form-string "category=VerifyStack" "$@"
}
expect "edit product with bad price rejected" 400 "$(edit_product --form-string "price=abc")"
expect "edit product with negative price rejected" 400 "$(edit_product --form-string "price=-3")"
uploads=$(dc emart-api sh -c 'ls /app/images | wc -l' | tr -d ' \r')
expect "edit product to a missing category rejected" 400 \
  "$(code -X PUT -H "Authorization: Bearer $ATOKEN" "$BASE/api/shop/$PID" --form-string "category=NoSuchCategory-$TS" -F "imageUrl=@$TMP/verify.png;type=image/png")"
expect "failed edits keep the product image" 200 "$(code "$BASE$IMG")"
create_product "$ATOKEN" "<b>bad</b>" >/dev/null
expect "failed edit and create leave no orphan upload" "$uploads" "$(dc emart-api sh -c 'ls /app/images | wc -l' | tr -d ' \r')"
create_product "$ATOKEN" "VerifyStack-2-$TS" >/dev/null; PID2=$(jq -r '.product._id // empty' "$TMP/product.json")
IMG2=$(jq -r '.product.imageUrl // empty' "$TMP/product.json")
[ -n "$IMG2" ] && dc emart-api rm -f "/app/images/$(basename "$IMG2")"
expect "delete product whose image file is missing" 200 "$(code -X DELETE -H "Authorization: Bearer $ATOKEN" "$BASE/api/shop/$PID2")"
expect "Node API still up after that" 200 "$(code "$BASE/api/shop/info")"
expect "same-origin request at another address (127.0.0.1)" 200 \
  "$(code -H 'Host: 127.0.0.1' -H 'Origin: http://127.0.0.1' "$BASE/api/shop/info")"
expect "mixed-case login path not served (would skip the rate limit)" 404 \
  "$(code -X POST -H 'Content-Type: application/json' -d '{}' "$BASE/api/User/login")"
expect "cross-site origin refused with 403" 403 "$(code -H 'Origin: http://evil.example' "$BASE/api/shop/info")"
curl -s -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/current" > "$TMP/current.json"
jq -e '.success and (.user | has("password") | not)' "$TMP/current.json" >/dev/null \
  && ok "user responses carry no password hash" || bad "user response leaks password hash"
# A far-future ship date per run, so test orders never fill up a real day.
SHIP="2099-$(printf '%02d' $(( TS % 12 + 1 )))-$(printf '%02d' $(( TS % 28 + 1 )))"
ORDER="{\"city\":\"Test\",\"street\":\"Test street\",\"ship\":\"$SHIP\",\"credit\":\"4111111111111111\"}"
curl -s -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d "$ORDER" "$BASE/api/shop/orders/$UID1" > "$TMP/order.json"
OID=$(jq -r '.order._id // empty' "$TMP/order.json")
if [ "$(jq -r '.order.user.credit // empty' "$TMP/order.json")" = "************1111" ]; then ok "order stores only a masked card number"
else bad "order card number not masked: $(head -c 200 "$TMP/order.json")"; fi
curl -s -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/orders" > "$TMP/orders.json"
jq -e '.success and ([.orders[] | keys[]] | unique == ["user"]) and ([.orders[].user | keys[]] | unique == ["ship"])' "$TMP/orders.json" >/dev/null \
  && ok "all-orders list gives normal users only ship dates" || bad "all-orders list leaks data: $(head -c 200 "$TMP/orders.json")"
curl -s -H "Authorization: Bearer $ATOKEN" "$BASE/api/shop/orders" > "$TMP/orders.json"
jq -e --arg o "$OID" '[.orders[] | select(._id == $o)] | length == 1' "$TMP/orders.json" >/dev/null \
  && ok "admin sees full orders" || bad "admin cannot see orders"
auth_post login "{\"email\":\"nobody-$TS@example.test\",\"password\":\"Wrong-password-1\"}" "$TMP/m1.json" >/dev/null
auth_post login "{\"email\":\"$EMAIL\",\"password\":\"Wrong-password-1\"}" "$TMP/m2.json" >/dev/null
m1=$(jq -r .message "$TMP/m1.json"); m2=$(jq -r .message "$TMP/m2.json")
if [ "$m1" = "$m2" ]; then ok "login error does not reveal registered emails"; else bad "login errors differ: '$m1' vs '$m2'"; fi
expect "search with regex characters" 200 "$(code -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/search/(a+)+")"
csp=$(curl -s -D - -o /dev/null "$BASE/" | tr -d '\r' | grep -i '^content-security-policy:')
case "$csp" in *"script-src 'self'"*) ok "gateway sends a Content-Security-Policy";; *) bad "no CSP header";; esac
curl -s "$BASE/" | grep -q 'onload=' && bad "index.html has inline event handlers (blocked by CSP)" || ok "index.html has no inline event handlers"

# ---------------------------------------------------------------- Java + MySQL
section "5. Books API + MySQL"
B="$BASE/webapi/books"; J='Content-Type: application/json'; AU="Authorization: Bearer $TOKEN"; AA="Authorization: Bearer $ATOKEN"
BOOK="{\"title\":\"VerifyStack-$TS\",\"author\":\"a\",\"publisher\":\"p\"}"
expect "create book without login" 401 "$(code -X POST "$B" -H "$J" -d "$BOOK")"
curl -s -o "$TMP/book.json" -w '%{http_code}' -X POST "$B" -H "$J" -H "$AU" -d "$BOOK" > "$TMP/code"
expect "create book as user, payload as the UI sends it" 201 "$(cat "$TMP/code")"
BID=$(jq -r '.id // empty' "$TMP/book.json")
expect "get book without login" 200 "$(code "$B/$BID")"
expect "get book with the UI's logged-out header" 200 "$(code -H 'Authorization: Bearer null' "$B/$BID")"
# JSON bodies go in variables: inside "$(...)" bash would brace-expand {a,b}.
UPDATE="{\"title\":\"VerifyStack-$TS\",\"description\":\"d2\",\"author\":\"a\",\"publisher\":\"p\",\"published\":true}"
expect "update book as user" 403 "$(code -X PUT "$B/$BID" -H "$J" -H "$AU" -d "$UPDATE")"
expect "update book as admin (set published)" 200 "$(code -X PUT "$B/$BID" -H "$J" -H "$AA" -d "$UPDATE")"
expect "delete all books as user" 403 "$(code -X DELETE "$B" -H "$AU")"
expect "delete all books without login" 401 "$(code -X DELETE "$B")"
expect "search books" 200 "$(code "$B?title=VerifyStack-$TS")"
expect "published books" 200 "$(code "$B/published")"
expect "invalid JSON rejected" 400 "$(code -X POST "$B" -H "$J" -H "$AU" -d '{bad')"
expect "CORS preflight from other origin rejected" 403 \
  "$(code -X OPTIONS "$B" -H 'Origin: http://evil.example' -H 'Access-Control-Request-Method: POST')"

# ---------------------------------------------------------------- persistence
if [ "$PERSIST" = 1 ]; then
  section "6. Persistence (docker compose down + up)"
  docker compose down >/dev/null 2>&1 && docker compose up -d >/dev/null 2>&1
  if wait_healthy; then ok "stack healthy again after restart"; else bad "stack not healthy after restart"; fi
  TOKEN=$(login "$EMAIL" "$PW"); ATOKEN=$(login "$AEMAIL" "$PW"); AA="Authorization: Bearer $ATOKEN"
  if [ -n "$TOKEN" ]; then ok "user survived restart (login works)"; else bad "user lost after restart"; fi
  expect "product survived restart" 200 "$(code -H "Authorization: Bearer $TOKEN" "$BASE/api/shop/products/$PID")"
  [ -n "$IMG" ] && expect "uploaded image survived restart" 200 "$(code "$BASE$IMG")"
  expect "book survived restart" 200 "$(code "$B/$BID")"
fi

# ---------------------------------------------------------------- cleanup
section "Cleanup"
if [ -n "$PID" ]; then
  expect "delete test product (and its image)" 200 \
    "$(code -X DELETE -H "Authorization: Bearer $ATOKEN" "$BASE/api/shop/$PID")"
fi
if [ -n "$BID" ]; then
  expect "delete test book" 204 "$(code -X DELETE "$B/$BID" -H "$AA")"
  expect "deleted book is gone" 404 "$(code "$B/$BID")"
  expect "deleting a missing book" 404 "$(code -X DELETE "$B/$BID" -H "$AA")"
fi
# No API deletes users or orders, so remove this run's test data in MongoDB.
n=$(mongo_eval "const u = db.users.find({email: {\$in: ['$EMAIL', '$AEMAIL']}}).toArray().map(x => x._id);
  db.orders.deleteMany({'user.userId': {\$in: u}}); db.categories.deleteMany({cat_name: 'VerifyStack', products: {\$size: 0}});
  print(db.users.deleteMany({_id: {\$in: u}}).deletedCount)" | tr -d '\r')
expect "delete test users and their orders" 2 "$n"

# ---------------------------------------------------------------- isolation
section "Network isolation"
for p in 27017 3306 5000 9000 8080; do
  if nc -z -G 2 localhost "$p" 2>/dev/null; then bad "port $p reachable from host"; else ok "port $p closed on host"; fi
done
if nc -z -G 2 localhost "$PORT" 2>/dev/null; then ok "gateway port $PORT open on host"; else bad "gateway port $PORT not open"; fi

resolves_node() { dc emart-api node -e "require('dns').lookup('$1',e=>process.exit(e?1:0))" 2>/dev/null; }
resolves_sh()   { dc "$1" nslookup "$2" >/dev/null 2>&1; }
resolves_node mongo && ok "emart-api resolves mongo" || bad "emart-api cannot resolve mongo"
resolves_node mysql && bad "emart-api can resolve mysql" || ok "emart-api cannot resolve mysql"
resolves_sh books-api mysql && ok "books-api resolves mysql" || bad "books-api cannot resolve mysql"
resolves_sh books-api mongo && bad "books-api can resolve mongo" || ok "books-api cannot resolve mongo"
for s in ui gateway; do for db in mongo mysql; do
  resolves_sh "$s" "$db" && bad "$s can resolve $db" || ok "$s cannot resolve $db"
done; done
for db in mongo mysql; do
  if dc "$db" timeout 3 bash -c '</dev/tcp/1.1.1.1/443' 2>/dev/null; then bad "$db has internet access"
  else ok "$db has no internet access"; fi
done

# ---------------------------------------------------------------- hardening
section "Container hardening"
for s in $APP_SERVICES; do
  id=$(docker compose ps -q "$s")
  ro=$(docker inspect -f '{{.HostConfig.ReadonlyRootfs}}' "$id")
  caps=$(docker inspect -f '{{join .HostConfig.CapDrop ","}}' "$id")
  uid=$(dc "$s" id -u 2>/dev/null | tr -d '\r')
  if [ "$ro" = true ] && [ "$caps" = ALL ] && [ -n "$uid" ] && [ "$uid" != 0 ]; then
    ok "$s: read-only root, all caps dropped, uid $uid"
  else
    bad "$s: read_only=$ro cap_drop=$caps uid=${uid:-?}"
  fi
done

# ---------------------------------------------------------------- summary
printf '\n\033[1mResult: %d passed, %d failed\033[0m\n' "$PASS" "$FAIL"
exit "$FAIL"
