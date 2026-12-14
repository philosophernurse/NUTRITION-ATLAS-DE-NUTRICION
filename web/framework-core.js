'use strict';
(function(root){
function calculate(input){
 const {amount,grams,unit,referenceUnit,referenceType,reference,basis}=input;
 if(amount===null||amount===undefined||amount==='')return {status:'missing',total:null,percent:null};
 if(basis!=='100g')return {status:'unresolved_basis',total:null,percent:null};
 const a=Number(amount),g=Number(grams);
 if(grams===''||grams===null||!Number.isFinite(a)||a<0||!Number.isFinite(g)||g<=0)return {status:'invalid',total:null,percent:null};
 const total=a*g/100;
 if(reference===null||reference===undefined||reference==='')return {status:'estimate',total,percent:null};
 if(unit!==referenceUnit)return {status:'incompatible_units',total,percent:null};
 const r=Number(reference);
 if(!Number.isFinite(r)||r<=0)return {status:'invalid_reference',total,percent:null};
 if(referenceType==='EAR')return {status:'method_required',total,percent:null};
 const percent=total/r*100;
 return {status:referenceType==='AI'&&total<r?'indeterminate':referenceType==='UL'?'review_scope':'planning_comparison',total,percent};
}
root.NutritionFrameworkCore={calculate};
if(typeof module!=='undefined')module.exports=root.NutritionFrameworkCore;
})(typeof globalThis!=='undefined'?globalThis:window);
