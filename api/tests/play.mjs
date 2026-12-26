// 시험에서 서버가 내려준 배치와 상자 목록만으로 행동 기록을 만든다. 엔진이 따라야 하는 계산과 같다.
const near=(a,b)=>Math.max(Math.abs(a.x-b.x),Math.abs(a.y-b.y))<=1;
/** 한 배치를 비우는 놓기 목록. 옮긴 뒤 같은 열의 물건이 내려오는 것까지 계산한다. */
export function clearBoard(board,limit){
  let left=board.map(i=>({...i}));const drops=[];
  while(left.length){
    const chain=start=>{const out=[start],rest=left.filter(b=>b!==start&&b.category===start.category);
      while(out.length<limit){const i=rest.findIndex(b=>near(b,out.at(-1)));if(i<0)break;out.push(...rest.splice(i,1));}return out;};
    const items=left.map(chain).sort((a,b)=>b.length-a.length)[0];
    drops.push({type:"sorting_drop",item_ids:items.map(i=>i.id),target:items[0].category,path:items.map(i=>[i.x,i.y])});
    left=left.filter(i=>!items.includes(i));
    for(let x=0;x<5;x++) left.filter(i=>i.x===x).sort((a,b)=>b.y-a.y).forEach((i,n)=>{i.y=3-n;});
  }
  return drops;
}
/** 시작부터 끝까지 가속하며 모든 상자를 맞히는 기록. 간격은 절반이되 min_gap_ms보다 짧지 않다. */
export function boostedOutbound(shift,firstSwitch,total){
  const events=[{seq:1,elapsed_ms:0,type:"boost_start"}];let at=0,route=firstSwitch,count=0;
  for(const box of shift.outbound_plan){
    const last=at;at+=Math.max(shift.belt.min_gap_ms,Math.ceil(box.gap_ms/2));
    if(at>=total) return {events,count};
    if(box.route!==route){events.push({seq:events.length+1,elapsed_ms:last,type:"switch_toggle"});route=box.route;}
    events.push({seq:events.length+1,elapsed_ms:at,type:"outbound_judgement",box_id:box.id});count++;
  }
  throw Error("상자 목록이 모자랍니다");
}
