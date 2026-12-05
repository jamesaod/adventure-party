// Coalesce only complete, replaceable presentation snapshots. Resource uploads,
// gameplay actions and snow/footfall events require a separate ordered channel.
export function createPresentationFrameQueue({session,send}){
 if(session==null||typeof send!=='function')throw Error('Frame queue requires a session and sender');
 let sequence=0,active=null,pending=null,closed=false;
 function pump(){if(closed||active||!pending)return;active=pending;pending=null;
  try{send(active);}catch(error){closed=true;active=pending=null;throw error;}}
 return {
  submit(snapshot){if(closed)return false;pending={session,sequence:++sequence,snapshot:structuredClone(snapshot)};pump();return true;},
  complete(message){if(closed||!active||message.session!==session||message.sequence!==active.sequence)return false;active=null;pump();return true;},
  close(){closed=true;active=pending=null;},
  get inFlight(){return active?.sequence??null;},get pending(){return pending?.sequence??null;}
 };
}
