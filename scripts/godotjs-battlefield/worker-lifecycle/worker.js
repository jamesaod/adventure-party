const {JSWorkerParent:parent}=require('godot.worker');parent.onmessage=m=>parent.postMessage(m);
