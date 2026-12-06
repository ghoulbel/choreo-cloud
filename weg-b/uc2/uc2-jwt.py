import json, time, base64, subprocess

def b64url(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()

priv = open('/home/ghoulbel/Documents/choreo-weg-b/uc2/transport-private.pem','rb').read()
payload = {
    'iss': 'demo-issuer-001',
    'sub': 'demo-user',
    'iat': int(time.time()),
    'exp': int(time.time()) + 3600,
    'scope': 'read',
}
header = {'alg':'RS256','typ':'JWT'}
seg = b64url(json.dumps(header).encode()) + '.' + b64url(json.dumps(payload).encode())
sig = subprocess.run(['openssl','dgst','-sha256','-sign','/home/ghoulbel/Documents/choreo-weg-b/uc2/transport-private.pem'],
                     input=seg.encode(), capture_output=True, check=True).stdout
print(seg + '.' + b64url(sig))
