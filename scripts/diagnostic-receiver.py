"""Local-only bounded diagnostic receiver. Never serves project files."""
import argparse,json,pathlib,re,threading
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from urllib.parse import urlsplit
parser=argparse.ArgumentParser();parser.add_argument('--directory',required=True);parser.add_argument('--port',type=int,default=8277);args=parser.parse_args()
folder=pathlib.Path(args.directory).resolve();folder.mkdir(parents=True,exist_ok=True);lock=threading.Lock()
class Handler(BaseHTTPRequestHandler):
 def log_message(self,*args):pass
 def origin(self):
  value=self.headers.get('Origin','');u=urlsplit(value)
  return value if u.scheme=='http' and u.hostname in ('127.0.0.1','localhost','::1') else None
 def reply(self,status):
  self.send_response(status)
  if self.origin():self.send_header('Access-Control-Allow-Origin',self.origin())
  self.send_header('Access-Control-Allow-Methods','POST, OPTIONS');self.send_header('Access-Control-Allow-Headers','Content-Type');self.end_headers()
 def do_OPTIONS(self):self.reply(204 if self.origin() else 403)
 def do_POST(self):
  if self.path not in ('/diagnostics','/checkpoint') or not self.origin():return self.reply(403)
  try:
   size=int(self.headers.get('Content-Length','0'))
   if not 0<size<=524288:return self.reply(413)
   data=json.loads(self.rfile.read(size));session=data.get('session','')
   if not re.fullmatch(r'[0-9]+-[a-z0-9]{1,12}',session):return self.reply(400)
   if self.path=='/checkpoint':
    if size>8192 or not isinstance(data.get('sequence'),int) or not isinstance(data.get('stage'),str):return self.reply(400)
    with lock:
     checkpoints=folder/'checkpoints';checkpoints.mkdir(exist_ok=True)
     path=checkpoints/(session+'.json');records=json.loads(path.read_text()) if path.exists() else []
     records=[r for r in records if r['sequence']!=data['sequence']]+[data]
     records=sorted(records,key=lambda r:r['sequence'])[-64:]
     tmp=path.with_suffix('.tmp');tmp.write_text(json.dumps(records,indent=2),encoding='utf-8');tmp.replace(path)
     for old in sorted(checkpoints.glob('*.json'),key=lambda p:p.stat().st_mtime,reverse=True)[8:]:old.unlink()
    return self.reply(204)
   if not isinstance(data.get('entries'),list):return self.reply(400)
   data['entries']=data['entries'][-256:];data['active']=data.get('active',[])[:64]
   with lock:
    path=folder/(session+'.json');tmp=folder/(session+'.tmp');tmp.write_text(json.dumps(data,indent=2),encoding='utf-8');tmp.replace(path)
    for old in sorted(folder.glob('*.json'),key=lambda p:p.stat().st_mtime,reverse=True)[8:]:old.unlink()
   self.reply(204)
  except (ValueError,TypeError,OSError):self.reply(400)
print('Diagnostics receiver: http://127.0.0.1:%d -> %s'%(args.port,folder),flush=True)
ThreadingHTTPServer(('127.0.0.1',args.port),Handler).serve_forever()
