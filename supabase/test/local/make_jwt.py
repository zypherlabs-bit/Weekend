import base64
import hashlib
import hmac
import json
import sys
import time

secret = sys.argv[1]
role = sys.argv[2]
sub = sys.argv[3] if len(sys.argv) > 3 else None
email = sys.argv[4] if len(sys.argv) > 4 else None

header = {"alg": "HS256", "typ": "JWT"}
payload = {"role": role, "iat": int(time.time()), "exp": int(time.time()) + 3600}
if sub:
    payload["sub"] = sub
if email:
    payload["email"] = email


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=")


signing_input = b".".join([
    b64(json.dumps(header, separators=(",", ":")).encode()),
    b64(json.dumps(payload, separators=(",", ":")).encode()),
])
signature = hmac.new(secret.encode(), signing_input, hashlib.sha256).digest()
print((signing_input + b"." + b64(signature)).decode())
