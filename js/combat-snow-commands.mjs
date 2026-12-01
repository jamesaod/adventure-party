// Durable commands live outside replaceable frame snapshots. Acknowledgement
// removes only commands confirmed applied by the snow owner.
let nextSession=0;
function journal(state){return state.commandJournal??=( {session:++nextSession,next:0,acknowledged:0,pending:[]} );}
export function enqueueSnowCommand(state,type,value){
 if(!['clear','depth','fill'].includes(type)||type==='depth'&&!Number.isFinite(value))throw Error('Invalid snow command');
 const log=journal(state),command={sequence:++log.next,type,...(type==='depth'?{value}:{})};log.pending.push(command);return command.sequence;
}
export function pendingSnowCommands(state){const log=state.commandJournal;return log?.pending.length?{session:log.session,after:log.acknowledged,commands:structuredClone(log.pending)}:null;}
export function acknowledgeSnowCommands(state,session,sequence){
 const log=state.commandJournal;if(!log||session!==log.session||!Number.isInteger(sequence)||sequence<=log.acknowledged||sequence>log.next)return false;
 log.acknowledged=sequence;log.pending=log.pending.filter(c=>c.sequence>sequence);return true;
}
export function createSnowCommandReceiver(){
 let session=null,applied=0;
 return {
  reset(nextSession,after=0){session=nextSession;applied=after;},
  apply(packet,handlers,{groundReady=true}={}){
   if(packet.session!==session)return null;
   for(const command of packet.commands){
    if(command.sequence<=applied)continue;
    if(command.sequence!==applied+1)throw Error('Snow command sequence gap');
    if(!['clear','depth','fill'].includes(command.type)||command.type==='depth'&&!Number.isFinite(command.value))throw Error('Invalid snow command');
    if(command.type!=='clear'&&!groundReady)break;
    handlers[command.type](command.value);applied=command.sequence;
   }
   return applied;
  }
 };
}
