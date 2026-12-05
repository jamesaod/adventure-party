import {resolveFlailContacts} from './flail-contact.mjs?v=skin3';
// A bounded gravity settle inside the death clip; no persistent physics state.
export function settleFlailBall(ball,tip,length,selected,contacts){
 const a=selected.assignment;
 const progress=!a||a.mode==='pose'||a.end===a.start?1:(selected.time-a.start)/(a.end-a.start);
 const t=Math.max(0,Math.min(1,(progress-.45)/.5)),w=t*t*(3-2*t);
 const resting=resolveFlailContacts([tip[0],Math.max((contacts.groundY??0)+contacts.ballRadius,tip[1]-length),tip[2]],tip,length,contacts).ball;
 return resolveFlailContacts(ball.map((n,i)=>n+(resting[i]-n)*w),tip,length,contacts).ball;
}
