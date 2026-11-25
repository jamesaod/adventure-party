import fs from 'node:fs';
import {combatSurfaceShaderSources} from '../js/combat-webgl.mjs';
import GLSLDecoder from './vendor/three-transpiler/GLSLDecoder.js';
import TSLEncoder from './vendor/three-transpiler/TSLEncoder.js';
import Transpiler from './vendor/three-transpiler/Transpiler.js';
for(const [name,source] of Object.entries({...combatSurfaceShaderSources,gpuVertexShader:combatSurfaceShaderSources.vertexShader})){
 const declarations=[],arrays=new Map();
 let text=source.replace(/#ifdef GPU_SURFACE([\s\S]*?)#endif/g,(_,body)=>name==='gpuVertexShader'?body:'').replace(/^\s*#.*$/gm,'');
 text=text.replace(/\b(uniform|varying|attribute)\s+(\w+)\s+([^;]+);/g,(_,kind,type,names)=>{
  for(const item of names.split(',')){const [,name,count]=item.trim().match(/^(\w+)(?:\[(\d+)\])?$/);declarations.push({kind,type,name,count:Number(count)||0});if(count)arrays.set(name,Number(count));}return '';
 });
 text=text.replace('float snowPhysicalDepth(vec3 coats)', 'float snowPhysicalDepth3(vec3 coats)').replaceAll('snowPhysicalDepth(', 'snowPhysicalDepth4(').replace('snowPhysicalDepth4(coats.rgb)', 'snowPhysicalDepth3(coats.rgb)');
 text=text.replace('vec3 bary=position;', 'vec3 bary=sourceBary;').replaceAll('gl_InstanceID','instanceId');
 const output=name.toLowerCase().includes('vertex')?'gl_Position':'gl_FragColor';
 text=text.replace('void main()',`vec4 main()`).replaceAll('return;','return '+output+';');
 text=text.slice(0,text.lastIndexOf('}'))+'return '+output+';\n}';
 text=text.replace(/if\(pool>0\.\)for(.*waterSlope\+=.*?;)\}/, 'if(pool>0.){for$1}}');
 const encoder=new TSLEncoder(),decoder=new GLSLDecoder();
 const emitExpression=encoder.emitExpression.bind(encoder);encoder.emitExpression=function(node,output){if(node.isFunctionCall&&node.name==='texelFetch')return this.emitExpression(node.params[0])+'.load('+this.emitExpression(node.params[1])+')';return emitExpression(node,output);};
 encoder.emitVariables=function(node,isRoot=true){this.addImport(node.type);return (isRoot?'const ':'')+node.name+' = '+(node.value?node.type+'( '+this.emitExpression(node.value)+' )':'property( '+JSON.stringify(node.type)+' )')+'.toVar()'+(node.next?', '+this.emitVariables(node.next,false):'');};
 const emitFunction=encoder.emitFunction.bind(encoder);encoder.emitFunction=function(node){for(const param of node.params)if(param.qualifier==='inout'||param.qualifier==='out')param.linker.assignments=[];const code=emitFunction(node);return node.type==='void'?code.replace(/\} \);\s*$/, "}, 'void' );\n"):code;};
 // The original declarations are wired to the shared owner's live uniforms below.
 let generated=new Transpiler(decoder,encoder).parse(text).replaceAll('{ , return:', '{ return:').replaceAll('.remainder(','.mod(');
 generated=generated.replace(/import \{[^}]+\} from 'three\/tsl';/,'').replaceAll('export const','const');
 generated=generated.replace(/textureSize\( (\w+), 0 \)/g,'$1.size()');
 generated=generated.replace(/const snowSampleDepth = \/\*@__PURE__\*\/ Fn\( \( \[ coats, uv \] \) => \{([\s\S]*?)\}, \{ coats: 'sampler2D', uv: 'vec2', return: 'float' \} \);/, 'const snowSampleDepth = (coats,uv)=>{$1};');
 generated=generated.replace(/\}, \{[^{}]*return: '(\w+)' \} \);/g, "}, '$1' );");
 const names=new Set(declarations.map(d=>d.name));names.add('uv');
 const imports=[...new Set([...encoder.imports,'attribute','varyingProperty','property','cameraProjectionMatrix','instanceIndex','int'])].filter(n=>!names.has(n));
 let bindings="const sourceBary=attribute('position','vec3'),instanceId=int(instanceIndex);\nconst uv=TSL.uv(),position=attribute('position','vec3'),projectionMatrix=cameraProjectionMatrix,"+output+"=property('vec4');\n";
 for(const d of declarations){let expr;if(d.kind==='uniform'){if(d.type==='sampler2D')expr=`image('${d.name}')`;else if(d.count)expr=`array('${d.name}','${d.type}',${d.count})`;else expr=`live(uniforms,'${d.name}','${d.type}')`;}else if(d.kind==='varying')expr=`varyings.${d.name}??=(varyingProperty('${d.type}','${d.name}'))`;else expr=`attribute('${d.name}','${d.type}')`;bindings+=`const ${d.name}=${expr};\n`;}
 const module="import * as TSL from '../assets/vendor/three-webgpu/three.tsl.min.js';\nimport {live} from './combat-webgpu-nodes.mjs';\nconst {"+imports.join(',')+"}=TSL;\nexport const declarations="+JSON.stringify(declarations)+";\nexport function createStage(uniforms,varyings,image,array){\n"+bindings+generated+'\nreturn main();\n}\n';
 const destination=new URL('../js/combat-webgpu-surface-'+name+'.mjs',import.meta.url);if(process.argv.includes('--check')){if(fs.readFileSync(destination,'utf8')!==module)throw Error('Regenerate native terrain shader: '+name);}else fs.writeFileSync(destination,module);

 console.log((process.argv.includes('--check')?'Verified ':'Generated ')+name);
}



