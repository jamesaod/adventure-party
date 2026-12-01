export const editingDraftKey=id=>'mob:'+id;
export function chooseEditingDraft(entry,...candidates){return candidates.filter(v=>v?.draft?.publishedSource?.id===entry.id&&v.files?.['model.bin']).sort((a,b)=>(b.savedAt||0)-(a.savedAt||0))[0]||null;}
