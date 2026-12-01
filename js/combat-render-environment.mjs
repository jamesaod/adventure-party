// Read-only per-frame inputs. Snow commands and persistent field mutations are
// deliberately excluded: they must not be dropped when presentation coalesces.
export function readBrowserRenderEnvironment(){
 return {time:performance.now(),weather:globalThis.getWeatherSnapshot?.()??null,
  solar:globalThis.adventurePartySolar?.state?.()??null,
  hidden:globalThis.document?.visibilityState==='hidden',
  reducedMotion:globalThis.matchMedia?.('(prefers-reduced-motion: reduce)').matches??false,
  groundCoverEnabled:globalThis.adventurePartyGroundCover!==false};
}
export function captureRenderEnvironment(input){
 if(!input||!Number.isFinite(input.time)||['hidden','reducedMotion','groundCoverEnabled'].some(k=>typeof input[k]!=='boolean'))throw Error('A complete render environment snapshot is required.');
 return structuredClone(input);
}
