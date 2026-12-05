func recount()->void:
 helper_revision+=1
 stride=ceili(float(size)/32)
 eligible_spans.clear()
 var bits0:=PackedInt32Array();bits0.resize(stride*size)
 var bits1:=PackedInt32Array();bits1.resize(stride*size)
 var rows0:=PackedInt32Array();rows0.resize(size+1)
 var rows1:=PackedInt32Array();rows1.resize(size+1)
 var total:=0;var missing0:=0;var missing1:=0;var progress:=0.0
 var run_start:=-1
 # Browser recount uses row-local counts and directly mutable typed arrays.
 # Godot packed arrays nested inside Array must not be mutated per texel.
 for y:int in size:
  if cancelled():return
  var h0:=0;var h1:=0;var base:=y*size;var word_base:=y*stride
  for x:int in size:
   var i:=base+x
   if run_start>=0 and (eligible[i]==0 or x==0):
    eligible_spans.append_array([run_start,i,total]);run_start=-1
   if eligible[i]==0:continue
   if run_start<0:run_start=i
   total+=1
   if exposure[i]==0:progress+=3.0;continue
   var p:=i*4;var q:=i*3
   var a:int=coats[p];var b:int=coats[p+1];var c:int=coats[p+2]
   var cap0:int=limits[q];var cap1:int=limits[q+1];var cap2:int=limits[q+2]
   if (a|b|c)==0:
    if cap0==0:progress+=1.0
    if cap1==0:progress+=1.0
    if cap2==0:progress+=1.0
   else:
    progress+=1.0 if cap0==0 else minf(1.0,blend_table[a]/maxf(0.000001,blend_table[cap0]))
    progress+=1.0 if cap1==0 else minf(1.0,blend_table[b]/maxf(0.000001,blend_table[cap1]))
    progress+=1.0 if cap2==0 else float(c)/cap2
   var word:=word_base+(x>>5);var bit:=1<<(i&31)
   if a<mini(COMPLETE,cap0):bits0[word]|=bit;h0+=1
   if b<mini(COMPLETE,cap1):bits1[word]|=bit;h1+=1
  rows0[y+1]=h0;rows1[y+1]=h1;missing0+=h0;missing1+=h1
 if run_start>=0:eligible_spans.append_array([run_start,eligible.size(),total])
 for i:int in range(1,size+1):
  var parent:int=i+(i&-i)
  if parent<=size:rows0[parent]+=rows0[i];rows1[parent]+=rows1[i]
 missing=[bits0,bits1];rows=[rows0,rows1]
 missing_counts=PackedInt32Array([missing0,missing1,total]);coat_progress=progress
