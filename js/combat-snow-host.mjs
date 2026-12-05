// Browser adapter for the existing snow state and presentation scheduler.
// A worker supplies its own persistent state, frame clock and request channel.
export function createBrowserSnowHost(){return {
 getState:()=>globalThis.adventurePartySnow,
 now:()=>performance.now(),
 isHidden:()=>globalThis.document?.visibilityState==='hidden',
 requestFrame:()=>globalThis.requestCombatAnimationTick?.(()=>globalThis.draw?.())
};}
