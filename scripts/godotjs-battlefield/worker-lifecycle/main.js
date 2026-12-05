const g=require('godot'),{JSWorker}=require('godot.worker');
exports.default=class Test extends g.Node {
_ready(){this.elapsed=0;this.acknowledged=false;this.finished=false;this.worker=new JSWorker('res://worker.js');this.worker.onmessage=()=>{this.acknowledged=true;};this.worker.postMessage('ready');}
_process(dt){this.elapsed+=dt;if(this.elapsed>10){console.error('WORKER_FIX_TIMEOUT');this.get_tree().quit(1);return;}if(!this.acknowledged)return;if(!this.finished){this.finished=true;this.deadline=this.elapsed+.25;if(g.OS.get_environment('GODOTJS_ABANDON')!=='1'){this.worker.onmessage=undefined;this.worker.terminate();}}if(this.elapsed>this.deadline){console.log('WORKER_FIX_FIXTURE_PASS');this.get_tree().quit(0);}}
};