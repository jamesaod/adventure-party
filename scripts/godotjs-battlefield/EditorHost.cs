using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;

// The Godot window owns the WebView. A separate STA pumps WebView2's COM callbacks.
using System.Threading.Tasks;
class EditorHost {
 static Task<string> gateMesh;
 static string GenerateGate(){
  string dir=AppDomain.CurrentDomain.BaseDirectory;
  string blender=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),@"Blender Foundation\Blender 5.1\blender.exe");
  string outPath=Path.Combine(profile,"gate-mesh.json");
  if(!File.Exists(blender))throw new Exception("CreateGate requires Blender 5.1.");
  var info=new System.Diagnostics.ProcessStartInfo(blender,"-b --factory-startup --disable-autoexec GeometryNodesFrenchHous.blend --python-exit-code 1 --python create_gate.py -- \""+outPath+"\"");
  info.WorkingDirectory=dir;info.UseShellExecute=false;info.CreateNoWindow=true;
  using(var p=System.Diagnostics.Process.Start(info)){
   if(!p.WaitForExit(45000)||p.ExitCode!=0)throw new Exception("Blender CreateGate failed.");
  }
  return File.ReadAllText(outPath);
 }

 [StructLayout(LayoutKind.Sequential)] struct Rect { public int left,top,right,bottom; }
 [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr hwnd,out Rect r);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd,out uint pid);
 static CoreWebView2Controller control;
 static Timer timer=new Timer();
 static string profile,mode;
 static int result=1;
 static bool Valid(IntPtr window,uint expected){
  uint pid;return GetWindowThreadProcessId(window,out pid)!=0 && pid==expected;
 }
 static void Finish(int code,string message){
  if(timer.Enabled){
   timer.Stop();result=code;
   File.WriteAllText(Path.Combine(profile,"editor-status.txt"),message);
   Application.ExitThread();
  }
 }
 [STAThread] static int Main(string[] args){
  if(args.Length!=4)return 2;
  mode=args[3];profile=args[2];Directory.CreateDirectory(profile);
  var window=new IntPtr(long.Parse(args[0]));
  var pid=uint.Parse(args[1]);
  if(!Valid(window,pid))return 3;
  Application.EnableVisualStyles();
  System.Threading.SynchronizationContext.SetSynchronizationContext(new WindowsFormsSynchronizationContext());
  var started=DateTime.UtcNow;
  timer.Interval=75;
  timer.Tick+=(s,e)=>{
   if((mode=="test"||mode=="alder-test") && (DateTime.UtcNow-started).TotalSeconds>115){Finish(1,"Timeout");return;}
   Rect r;
   if(!Valid(window,pid)||!GetClientRect(window,out r)){Finish(0,"Parent closed");return;}
   if(control!=null && r.right>0 && r.bottom>0){
    var size=new Rectangle(0,0,r.right,r.bottom);
    if(control.Bounds!=size)control.Bounds=size;
   }
  };
  timer.Start();Open(window,args[3]=="test");
  Application.Run();
  if(control!=null)control.Close();
  return result;
 }
 static async void Open(IntPtr window,bool test){
  try {
   var env=await CoreWebView2Environment.CreateAsync(null,Path.Combine(profile,"WebView"));
   control=await env.CreateCoreWebView2ControllerAsync(window);
   var web=control.CoreWebView2;
   web.SetVirtualHostNameToFolderMapping("adventure-party.example",Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"../workshop")),CoreWebView2HostResourceAccessKind.Deny);
   web.Settings.AreDevToolsEnabled=test;
   await web.AddScriptToExecuteOnDocumentCreatedAsync("window.combatMeadow='data:image/png;base64,"+Convert.ToBase64String(File.ReadAllBytes(Path.Combine(profile,"meadow.png")))+"';window.combatGain='"+Convert.ToBase64String(File.ReadAllBytes(Path.Combine(profile,"gain.bin")))+"';");
   var root=Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"../workshop"))+Path.DirectorySeparatorChar;
   web.AddWebResourceRequestedFilter("https://adventure-party.example/*",CoreWebView2WebResourceContext.All);
   web.WebResourceRequested+=(s,e)=>{
    var url=new Uri(e.Request.Uri);
    if(!url.AbsolutePath.EndsWith(".mjs"))return;
    var file=Path.GetFullPath(Path.Combine(root,url.AbsolutePath.TrimStart('/')));
    if(file.StartsWith(root,StringComparison.OrdinalIgnoreCase)&&File.Exists(file))
     e.Response=env.CreateWebResourceResponse(new MemoryStream(File.ReadAllBytes(file)),200,"OK","Content-Type: text/javascript");
   };
   web.NewWindowRequested+=(s,e)=>e.Handled=true;
   web.NavigationStarting+=(s,e)=>{
    var url=new Uri(e.Uri);
    if(url.GetLeftPart(UriPartial.Authority)!="https://adventure-party.example"){e.Cancel=true;return;}
    if(url.AbsolutePath=="/index.html"){e.Cancel=true;Finish(0,"Returned to title");}
   };
   web.ProcessFailed+=(s,e)=>{if(e.ProcessFailedKind==CoreWebView2ProcessFailedKind.BrowserProcessExited)Finish(1,"Browser process exited");};
   web.NavigationCompleted+=(s,e)=>{if(!e.IsSuccess && e.WebErrorStatus!=CoreWebView2WebErrorStatus.OperationCanceled)Finish(1,e.WebErrorStatus.ToString());};
   // Short-lived request mailbox in this editor's private profile.
   string query=Path.Combine(profile,"ground-query"),reply=Path.Combine(profile,"ground-reply"),tag=null;
   File.Delete(query);File.Delete(reply);
   string battle=Path.Combine(profile,"battle-query"),back=Path.Combine(profile,"battle-return");
   File.Delete(back);
   web.WebMessageReceived+=async(s,e)=>{
    if(!e.Source.StartsWith("https://adventure-party.example/"))return;
    var msg=e.TryGetWebMessageAsString();
    if(mode=="alder-test" && msg.StartsWith("alder:")){
     string data=msg.Substring(6);
     if(data.StartsWith("{")){
      File.WriteAllText(Path.Combine(profile,"alderwick.json"),data);Finish(0,"PASS");
     }else if(data.Length>2 && "0123".Contains(data.Substring(0,1)) && data[1]==':'){
      File.WriteAllBytes(Path.Combine(profile,"alderwick-"+data[0]+".jpg"),Convert.FromBase64String(data.Substring(2)));
     }else Finish(1,data);
     return;
    }
    if(msg=="create-gate"){
     try{
      if(gateMesh==null)gateMesh=Task.Run(new Func<string>(GenerateGate));
      var data=await gateMesh;
      web.PostWebMessageAsString("gate:"+data);
     }catch(Exception ex){gateMesh=null;web.PostWebMessageAsString("gate-error:"+ex.Message);}
     return;
    }
    if(msg.StartsWith("battle:")&&control.IsVisible){
     File.WriteAllText(battle+".tmp",msg.Substring(7));
     control.IsVisible=false;
     File.Move(battle+".tmp",battle);return;
    }
    if(!msg.StartsWith("ground:")||msg.Length<45||msg.Length>250000||tag!=null)return;
    tag=msg.Substring(0,44);
    File.WriteAllText(query+".tmp",msg.Substring(44));File.Move(query+".tmp",query);
   };
   timer.Tick+=(s,e)=>{
    if(File.Exists(back)){
     string states=File.ReadAllText(back);
     File.Delete(back);control.IsVisible=true;
     control.MoveFocus(CoreWebView2MoveFocusReason.Programmatic);
     web.PostWebMessageAsString("battle-return:"+states);
    }
    if(tag==null||!File.Exists(reply))return;
    var result=File.ReadAllText(reply);
    File.Delete(reply);web.PostWebMessageAsString(tag+result);tag=null;
   };
   if(test){
    web.WebMessageReceived+=async(s,e)=>{var msg=e.TryGetWebMessageAsString();
     if(msg=="create-gate"||msg.StartsWith("ground:")||msg.StartsWith("battle:"))return;
     if(msg.StartsWith("front:")){
      File.WriteAllBytes(Path.Combine(profile,"house-stories.png"),Convert.FromBase64String(msg.Substring(6)));return;
     }
     if(msg=="capture"){
      using(var output=File.Create(Path.Combine(profile,"house-walk.png")))await web.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png,output);
      web.PostWebMessageAsString("captured");return;
     }
     Finish(msg=="PASS"?0:1,msg);};
    await web.AddScriptToExecuteOnDocumentCreatedAsync(@"
    addEventListener('load',async()=>{
     const wait=async f=>{for(let i=0;i<200;i++){if(f())return;await new Promise(r=>setTimeout(r,100))}throw Error(JSON.stringify(document.getElementById('mapPreviewCanvas')?.dataset)+' / '+document.getElementById('editorStatus')?.textContent+' / '+document.getElementById('mapPreviewStatus')?.textContent+' / '+document.body.innerText.slice(0,80))};
     const el=id=>document.getElementById(id);
     try{
      if(location.pathname=='/map-editor.html'){
       await wait(()=>el('mapSelect').options.length && el('mapName').value && el('encounterMob').options.length);
       if(sessionStorage.checked){
        const draft=JSON.parse(localStorage.getItem('adventure-party:exploration-draft:v1'));
        const home=draft.maps.find(m=>m.id===el('mapSelect').value);
        if(home?.forts?.['10,7']!=='tower'||home.forts['13,7']!=='rampart'||home.forts['12,7']!=='gateEW')throw Error('Fortifications lost');
        if(!home||home.environment[0][0]!=='o'||home.ground[0][0]!=='g'||home.timberHomes?.length!==1||home.edges.filter(e=>e.material==='timber-frame').length!==12||home.doors.length!==1)throw Error('Saved house missing');
        if(el('mapName').value!=sessionStorage.expected)throw Error('Draft lost');chrome.webview.postMessage('PASS');return}
       const count=el('mapSelect').options.length;
       el('newMap').click();if(el('mapSelect').options.length!=count+1)throw Error('New map');
       el('undo').click();if(el('mapSelect').options.length!=count)throw Error('Undo');
       el('newMap').click();
       const select=(id,value)=>{el(id).value=value;el(id).dispatchEvent(new Event('change'))};
       select('editorView','wall');select('wallTexture','timber-frame');
       document.querySelector('#editorGrid button[data-x=\'5\'][data-z=\'5\']').click();
       if(!document.querySelector('.wall-face[data-material=timber-frame]'))throw Error('Timber brush');
       const timber=new Image();timber.src='assets/textures/exploration/timber-frame.svg';await timber.decode();
       el('undo').click();
       select('editorView','floor');
       for(const [brush,z] of [['ground-brick-road',8],['ground-stone-courtyard',9]]){
        select('floorTool',brush);
        if(el('floorTool').value!==brush)throw Error('Missing paving brush');
        for(let x=6;x<=10;x++)el('editorGrid').querySelector('button[data-x='+CSS.escape(String(x))+'][data-z='+CSS.escape(String(z))+']').click();
       }
       el('houseTool').click();
       const grid=el('editorGrid'),square=i=>grid.querySelector('button[data-x='+CSS.escape(String(i))+'][data-z='+CSS.escape(String(i-3))+']');
       const drag=(type,i,z=i-3)=>{
        const target=grid.querySelector('button[data-x='+CSS.escape(String(i))+'][data-z='+CSS.escape(String(z))+']'),r=target.getBoundingClientRect();
        target.dispatchEvent(new PointerEvent(type,{bubbles:true,pointerId:1,buttons:type==='pointerup'?0:1,clientX:r.left+r.width/2,clientY:r.top+r.height/2}));
       };
       square(9).scrollIntoView({block:'center',inline:'center'});
       const countEdges=()=>new Set(Array.from(grid.querySelectorAll('.edge-mark:not(.empty)'),e=>e.dataset.edge)).size;
       const before=countEdges();
       // Synthetic pointer events have no OS capture target.
       grid.setPointerCapture=()=>{};
       const draw=()=>{drag('pointerdown',7);drag('pointermove',9);drag('pointerup',9)};
       draw();
       if(countEdges()!==before+12)throw Error('House placement '+' '+document.body.innerText.slice(0,300));
       el('undo').click();if(countEdges()!==before)throw Error('House undo');
       draw();
       el('houseRoofColor').value='green';el('houseRoof').value='straight';el('houseWalls').value='brick';el('houseStories').value='2';el('housePalette').value='slate';el('houseRidge').value='ew';drag('pointerdown',8);drag('pointerup',8);
       el('eraseAll').click();drag('pointerdown',9);drag('pointermove',7);drag('pointerup',7);
       if(countEdges()!==before)throw Error('Erase All left house edges');
       el('undo').click();

       if(countEdges()!==before+12)throw Error('House redraw');
       const preview=el('mapPreviewCanvas');
       await wait(()=>preview.dataset.houses==='1');
       el('cutaway').click();await wait(()=>preview.dataset.houses==='0');
       el('cutaway').click();await wait(()=>preview.dataset.houses==='1');
       select('editorView','construction');
       el('rampartTool').click();
       square(12).scrollIntoView({block:'center',inline:'center'});
       drag('pointerdown',10,7);drag('pointermove',14,7);drag('pointerup',14,7);
       await wait(()=>preview.dataset.forts==='5');
       select('constructionTool','gate');
       drag('pointerdown',12,7);drag('pointerup',12,7);
       await wait(()=>preview.dataset.gates==='1');
       el('towerTool').click();
       drag('pointerdown',10,7);drag('pointerup',10,7);
       delete grid.setPointerCapture;
       el('savePack').click();sessionStorage.expected=el('mapName').value;sessionStorage.checked='1';
       if(el('mapPreviewStatus').textContent.includes('unavailable'))throw Error('Preview unavailable');
       const check=JSON.parse(localStorage.getItem('adventure-party:exploration-draft:v1')).maps.find(m=>m.id===el('mapSelect').value);
       if(check.ground[8].slice(6,11)!=='bbbbb'||check.ground[9].slice(6,11)!=='kkkkk')throw Error('Saved paving '+check.ground);
       if(check.timberHomes[0].roofColor!=='green'||check.timberHomes[0].roofType!=='straight'||check.timberHomes[0].walls!=='brick'||check.timberHomes[0].stories!==2||check.timberHomes[0].palette!=='slate'||check.timberHomes[0].ridge!=='ew'||check.timberHomes[0].front!=='s')throw Error('Independent roof orientation failed');
       sessionStorage.entry=String(check.doors[0].x);
       const T=await import('/assets/vendor/three/three.module.min.js');
       const {loadHomes,placeHomes}=await import('/js/house-mesh.mjs');
       const stage=new T.Scene(),camera=new T.OrthographicCamera(-5.025,5.025,2.11,-2.11,.1,60);
       const renderer=new T.WebGLRenderer({antialias:true});
       renderer.setSize(880,370);
       renderer.setSize(880,500);
       camera.top=5.025*500/880;camera.bottom=-camera.top;camera.updateProjectionMatrix();
       camera.left=-5.3;camera.right=5.3;camera.top=5.3*500/880;camera.bottom=-camera.top;camera.updateProjectionMatrix();
       camera.position.set(-15,12.6,9);camera.lookAt(0,6.6,0);
       stage.background=new T.Color(0x303338);
       const light=new T.DirectionalLight(0xfff5e8,2.1);light.position.set(4,8,7);
       stage.add(light,new T.HemisphereLight(0xffffff,0x998877,1.45));
       const plans=await loadHomes(check);
       const {meadow,timberHome}=await import('/js/timber-home.mjs');
       let row=meadow('row','Row');
       ['terracotta','slate','teal','cobalt'].forEach((palette,i)=>{
        row=timberHome(row,{x:2+i*3,z:4},{x:4+i*3,z:6},'s',i===2?'ns':'ew',palette,[1,2,3,1][i],i===3?'timber':i===2?'brick':'stone','',['green','charcoal','clay',''][i]);
       });
       renderer.setSize(1280,600);
       camera.left=-21;camera.right=21;camera.top=21*600/1280;camera.bottom=-camera.top;
       camera.position.set(30,20,55);camera.lookAt(22.5,5.7,15);camera.updateProjectionMatrix();
       if(placeHomes(stage,await loadHomes(row),3,3.5)!==4)throw Error('Missing row house');
       renderer.render(stage,camera);
       chrome.webview.postMessage('front:'+renderer.domElement.toDataURL().split(',')[1]);
       renderer.dispose();
       const {TEST_KEY}=await import('/js/exploration-authoring.mjs');
       el('testMap').click();
       // Exercise clipped tiles in combat without altering the saved editor draft.
       const snapshot=JSON.parse(sessionStorage.getItem(TEST_KEY));
       const maps=snapshot.pack.maps;
       const target=maps.findIndex(m=>m.id===check.id);
       maps[target]=timberHome(maps[target],{x:4,z:4},{x:6,z:6},'s','ew','teal',2);
       sessionStorage.setItem(TEST_KEY,JSON.stringify(snapshot));
      }else{
       await wait(()=>el('loading').hidden && document.querySelector('canvas') && el('returnLink').href.includes('map-editor'));
       const rect=el('viewport').getBoundingClientRect();
       if(el('pixelView').checked||el('view').width!==Math.round(rect.width*devicePixelRatio)||el('view').height!==Math.round(rect.height*devicePixelRatio))throw Error('Native viewport resolution failed');
       if(!(Number(el('view').dataset.tufts)>0))throw Error('Missing grass');
       if(el('view').dataset.forts!=='4')throw Error('Missing forts in walk');
       if(el('view').dataset.houses!=='2')throw Error('Missing house in walk');
       await new Promise(r=>setTimeout(r,450));
       await new Promise(r=>{chrome.webview.addEventListener('message',r,{once:true});chrome.webview.postMessage('capture')});
       const step=async action=>{
        document.querySelector('[data-action='+action+']').click();
        await new Promise(r=>setTimeout(r,480));
       };
       const fightGate=async()=>{
        const b=el('patrol');b.click();await wait(()=>!b.disabled);
        if(b.dataset.error)throw Error(b.dataset.error);
       };
       for(let i=0;i<4;i++)await step('strafeRight');
       for(let i=0;i<7;i++)await step('forward');
       if(el('view').dataset.position!=='12,8,0')throw Error('Closed gate collision');
       await step('door');await step('forward');await step('back');
       if(el('view').dataset.position!=='12,8,0')throw Error('Gate passage');
       await fightGate();
       if(el('view').dataset.raisedGates!=='[]')throw Error('Combat gate close did not persist');
       await step('forward');
       if(el('view').dataset.position!=='12,8,0')throw Error('Gate movement after combat');
       await fightGate();
       if(!JSON.parse(el('view').dataset.raisedGates).includes('gate:12,7'))throw Error('Combat gate open did not persist');
       await step('forward');
       if(el('view').dataset.position!=='12,7,0')throw Error('Gate did not reopen');
       await step('back');await step('door');
       for(let i=0;i<4;i++)await step('strafeLeft');
       for(let i=0;i<6;i++)await step('back');
       const dx=Number(sessionStorage.entry)-8;
       for(let i=0;i<Math.abs(dx);i++)await step(dx<0?'strafeLeft':'strafeRight');
       for(let i=0;i<7;i++)await step('forward');
       await step('forward');
       if(el('view').dataset.position!==sessionStorage.entry+',7,0')throw Error('Closed door collision');
       const outside=el('view').dataset.position;
       for(let i=0;i<10-Number(sessionStorage.entry);i++)await step('strafeRight');
       if(el('view').dataset.position!=='9,7,0')throw Error('Tower collision failed');
       for(let i=0;i<9-Number(sessionStorage.entry);i++)await step('strafeLeft');
       if(el('view').dataset.position!==outside)throw Error('Return from tower failed');
       const fight=async()=>{
        const start=el('view').dataset.position,b=el('patrol');b.click();await wait(()=>!b.disabled);
        if(b.dataset.error)throw Error(b.dataset.error);
        if(el('view').dataset.position!==start)throw Error('Walk position lost');
       };
       await fight();await step('door');await fight();await step('forward');
       if(el('view').dataset.position!==sessionStorage.entry+',6,0')throw Error('Entry failed '+el('view').dataset.position);
       await fight();
       el('returnLink').click();
      }
     }catch(e){chrome.webview.postMessage(String(e))}
    });");
   }
   control.IsVisible=true;
   web.Navigate("https://adventure-party.example/"+(mode=="alder-test"?"exploration.html?town=alderwick&probe=1":mode=="alder"?"exploration.html?town=alderwick":"map-editor.html"));
   control.MoveFocus(CoreWebView2MoveFocusReason.Programmatic);
  }catch(Exception e){Finish(1,e.ToString());}
 }
}
