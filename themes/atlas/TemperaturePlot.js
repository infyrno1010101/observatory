.pragma library
function record(s){return s.thermalRecord || s.gpu || {}}
function raw(s){return s.thermalHistory || s.gpuTemperatureHistory || []}
function display(value,unit){return typeof value==='number' && isFinite(value) ? (unit==='F' ? value*1.8+32:value):null}
function format(value,unit){var v=display(value,unit);return v===null ? '—':v.toFixed(1).replace(/\.0$/,'')+'°'+unit}
function values(s){var source=raw(s),result=[];for(var i=0;i<source.length;i++)result.push(display(source[i],s.temperatureUnit));return result}
function minimum(s){var low=0,source=raw(s);for(var i=0;i<source.length;i++)if(typeof source[i]==='number')low=Math.min(low,source[i]);return display(Math.floor(low/10)*10,s.temperatureUnit)}
function maximum(s){var high=100,source=raw(s),r=record(s);for(var i=0;i<source.length;i++)if(typeof source[i]==='number')high=Math.max(high,source[i]*1.1);for(var key of ['high','critical'])if(typeof r[key]==='number')high=Math.max(high,r[key]);return display(high,s.temperatureUnit)}
function references(s){var r=record(s),result=[],unit=s.temperatureUnit || 'C';if(typeof r.high==='number' && r.high!==r.critical)result.push({value:display(r.high,unit),label:'HIGH '+format(r.high,unit),color:'#d6bf87'});if(typeof r.critical==='number')result.push({value:display(r.critical,unit),label:(r.critical===r.high ? 'HIGH/CRIT ':'CRITICAL ')+format(r.critical,unit),color:'#de9fa8'});return result}
