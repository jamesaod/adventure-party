// One indexed mesh: ten alternating oval links, 960 triangles, no link physics.
// Unit-length Y axis matches the existing endpoint-driven rod transforms.
export function createFlailChainGeometry(T,{length=1}={}){
 const positions=[],normals=[],indices=[],links=10,around=12,tube=4;
 const spacing=length/links,ry=spacing*.62,rx=.016,wire=.004;
 for(let link=0;link<links;link++){
  const center=-length/2+wire+ry+link*(length-2*(ry+wire))/(links-1),turn=link%2?Math.PI/2:0;
  for(let i=0;i<around;i++){
   const a=i/around*Math.PI*2,ca=Math.cos(a),sa=Math.sin(a);
   // Ellipse normal in the link plane.
   const n=new T.Vector3(ca/rx,sa/ry,0).normalize();
   for(let j=0;j<tube;j++){
    const b=j/tube*Math.PI*2,cb=Math.cos(b),sb=Math.sin(b);
    const x=rx*ca+wire*n.x*cb,y=center+ry*sa+wire*n.y*cb,z=wire*sb;
    positions.push(x*Math.cos(turn)+z*Math.sin(turn),y,-x*Math.sin(turn)+z*Math.cos(turn));
    normals.push(n.x*cb*Math.cos(turn)+sb*Math.sin(turn),n.y*cb,-n.x*cb*Math.sin(turn)+sb*Math.cos(turn));
    const base=link*around*tube,u=base+i*tube+j,v=base+((i+1)%around)*tube+j,w=base+((i+1)%around)*tube+(j+1)%tube,q=base+i*tube+(j+1)%tube;
    indices.push(u,v,q,v,w,q);
   }
  }
 }
 const geometry=new T.BufferGeometry();geometry.setAttribute('position',new T.Float32BufferAttribute(positions,3));geometry.setAttribute('normal',new T.Float32BufferAttribute(normals,3));geometry.setIndex(indices);geometry.computeBoundingBox();geometry.computeBoundingSphere();geometry.name='FlailLinkedChain';return geometry;
}
