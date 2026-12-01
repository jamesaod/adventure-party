// Physical viewport used by the active draw, including target mip sizing.
export function combatRenderViewport(renderer,out){
 if(renderer.getCurrentViewport)return renderer.getCurrentViewport(out);
 const target=renderer.getRenderTarget();
 if(target)out.copy(target.viewport);
 else renderer.getViewport(out).multiplyScalar(renderer.getPixelRatio());
 out.floor();
 const mip=renderer.getActiveMipmapLevel();
 out.z>>=mip;out.w>>=mip;
 return out;
}
