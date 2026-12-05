// Original browser ability rules; corrected PHB Strength 1/2 penalties for reduced-score effects.
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
function strengthMods(score,exceptional=0){
  // PHB Table 1: giant-strength scores must not fall through to ordinary 18.
  if(score>=19){const [hit,damage]=[[3,7],[3,8],[4,9],[4,10],[5,11],[6,12],[7,14]][Math.min(25,Math.floor(score))-19];return {hit,damage};}
  if(score<=1) return {hit:-5,damage:-4};
  if(score===2) return {hit:-3,damage:-2};
  if(score<=3) return {hit:-3,damage:-1};
  if(score<=5) return {hit:-2,damage:-1};
  if(score<=7) return {hit:-1,damage:0};
  if(score<=15) return {hit:0,damage:0};
  if(score===16) return {hit:0,damage:1};
  if(score===17) return {hit:1,damage:1};

  if(score===18 && exceptional){
    if(exceptional<=50) return {hit:1,damage:3};
    if(exceptional<=75) return {hit:2,damage:3};
    if(exceptional<=90) return {hit:2,damage:4};
    if(exceptional<=99) return {hit:2,damage:5};
    return {hit:3,damage:6};
  }

  return {hit:1,damage:2};
}

const DEXTERITY_TABLE={
  1:  {reaction:-6, missile:-6, defensive: 5},
  2:  {reaction:-4, missile:-4, defensive: 5},
  3:  {reaction:-3, missile:-3, defensive: 4},
  4:  {reaction:-2, missile:-2, defensive: 3},
  5:  {reaction:-1, missile:-1, defensive: 2},
  6:  {reaction: 0, missile: 0, defensive: 1},
  7:  {reaction: 0, missile: 0, defensive: 0},
  8:  {reaction: 0, missile: 0, defensive: 0},
  9:  {reaction: 0, missile: 0, defensive: 0},
  10: {reaction: 0, missile: 0, defensive: 0},
  11: {reaction: 0, missile: 0, defensive: 0},
  12: {reaction: 0, missile: 0, defensive: 0},
  13: {reaction: 0, missile: 0, defensive: 0},
  14: {reaction: 0, missile: 0, defensive: 0},
  15: {reaction: 0, missile: 0, defensive:-1},
  16: {reaction: 1, missile: 1, defensive:-2},
  17: {reaction: 2, missile: 2, defensive:-3},
  18: {reaction: 2, missile: 2, defensive:-4},
  19: {reaction: 3, missile: 3, defensive:-4},
  20: {reaction: 3, missile: 3, defensive:-4},
  21: {reaction: 4, missile: 4, defensive:-5},
  22: {reaction: 4, missile: 4, defensive:-5},
  23: {reaction: 4, missile: 4, defensive:-5},
  24: {reaction: 5, missile: 5, defensive:-6},
  25: {reaction: 5, missile: 5, defensive:-6}
};

function dexterityAdjustments(score){
  const value=clamp(
    Number.isFinite(Number(score))
      ? Math.round(Number(score))
      : 10,
    1,
    25
  );

  return DEXTERITY_TABLE[value];
}

function formatSignedAdjustment(value){
  if(value>0) return `+${value}`;
  return String(value);
}


export {strengthMods,dexterityAdjustments};
