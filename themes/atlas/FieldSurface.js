.pragma library

// Compact-support density field. All six lobes contribute to the same isosurface.
var level = .20;
function density(lobes, x, y, z) {
    var total=0;
    for(var k=0;k<lobes.length;k++) {
        var l=lobes[k],dx=x-l.x,dy=y-l.y,dz=z-l.z;
        var q=1-(dx*dx*.72+dy*dy+dz*dz)*l.inv;
        if(q>0)total+=q*q*q;
    }
    return total;
}
function route(lobes,l,nx,ny,nz,d,out){
    var x=l.x+nx*d,y=l.y+ny*d,z=l.z+nz*d,total=0,cpu=0,gx=0,gy=0,gz=0;
    for(var k=0;k<lobes.length;k++){
        var item=lobes[k],dx=x-item.x,dy=y-item.y,dz=z-item.z,q=1-(dx*dx*.72+dy*dy+dz*dz)*item.inv;
        if(q<=0)continue;
        var weight=q*q*q,gradient=-6*q*q*item.inv;total+=weight;if(k<3)cpu+=weight;gx+=gradient*dx*.72;gy+=gradient*dy;gz+=gradient*dz;
    }
    out.f=total;out.df=gx*nx+gy*ny+gz*nz;out.rgx=gx;out.rgy=gy;out.rgz=gz;out.rcpu=total>1e-12 ? cpu/total:.5;
}
function project(lobes, origin, nx, ny, nz, layer, iterations, out, guess) {
    var l=lobes[origin],distance=guess>0 ? guess*l.r:0,converged=false,candidateError=0,lastRouteDistance=0;
    // Adjacent animation frames are close: use analytic derivatives to update the last root.
    if(distance>0){
        // Verify each routed point before advancing. Reuse its density and gradient
        // instead of evaluating density alone and then routing that same point again.
        for(var step=0;step<3;step++){
            lastRouteDistance=distance;route(lobes,l,nx,ny,nz,distance,out);
            candidateError=Math.abs(out.f-level);
            if(candidateError<.004){converged=true;break}
            if(step===2 || Math.abs(out.df)<1e-10)break;
            distance=Math.max(l.r*.05,Math.min(l.r*6.5,distance-Math.max(-l.r*.3,Math.min(l.r*.3,(out.f-level)/out.df))));
        }
    }
    // Bracketed fallback handles initial frames, large seeks and topology changes.
    if(!converged){
        var lo=0,hi=l.r*6.5,flo=density(lobes,l.x,l.y,l.z),fhi=density(lobes,l.x+nx*hi,l.y+ny*hi,l.z+nz*hi);
        for(var expand=0;expand<3 && fhi>=level;expand++){hi*=1.6;fhi=density(lobes,l.x+nx*hi,l.y+ny*hi,l.z+nz*hi)}
        for(var step=0;step<iterations;step++){
            var mid=(lo+hi)*.5,f=density(lobes,l.x+nx*mid,l.y+ny*mid,l.z+nz*mid);
            if(f>=level){lo=mid;flo=f}else{hi=mid;fhi=f}
        }
        distance=lo+(hi-lo)*Math.max(0,Math.min(1,(flo-level)/Math.max(1e-12,flo-fhi)));
    }
    out.distance=distance/l.r;
    var sx=l.x+nx*distance,sy=l.y+ny*distance,sz=l.z+nz*distance;
    out.error=converged ? candidateError:Math.abs(density(lobes,sx,sy,sz)-level);
    var x=l.x+nx*distance*layer,y=l.y+ny*distance*layer,z=l.z+nz*distance*layer;
    out.x=x;out.y=y;out.z=z;
    // For verified small surface updates, the routed analytic gradient supplies lighting.
    // Geometry is still checked at the new root; interiors and larger updates use exact shading.
    out.approximate=converged && layer===1 && Math.abs(distance-lastRouteDistance)<l.r*.03;
    if(out.approximate){
        var length=Math.sqrt(out.rgx*out.rgx+out.rgy*out.rgy+out.rgz*out.rgz);
        out.nx=length>1e-9 ? -out.rgx/length:nx;out.ny=length>1e-9 ? -out.rgy/length:ny;out.nz=length>1e-9 ? -out.rgz/length:nz;out.cpu=out.rcpu;
    }else shade(lobes,x,y,z,nx,ny,nz,out);
}
function shade(lobes,x,y,z,nx,ny,nz,out){
    var gx=0,gy=0,gz=0,total=0,cpu=0;
    for(var k=0;k<lobes.length;k++){
        var item=lobes[k],dx=x-item.x,dy=y-item.y,dz=z-item.z,q=1-(dx*dx*.72+dy*dy+dz*dz)*item.inv;
        if(q<=0)continue;
        var q2=q*q,weight=q2*q,gradient=-6*q2*item.inv;
        total+=weight;if(k<3)cpu+=weight;
        gx+=gradient*dx*.72;gy+=gradient*dy;gz+=gradient*dz;
    }
    var length=Math.sqrt(gx*gx+gy*gy+gz*gz);
    out.nx=length>1e-9 ? -gx/length:nx;out.ny=length>1e-9 ? -gy/length:ny;out.nz=length>1e-9 ? -gz/length:nz;out.cpu=total>1e-12 ? cpu/total:.5;
}

// Fixed directional neighbors, computed only when animation quality changes.
// Interior samples remain free particles; each strand stays on one source lobe.
function weave(points) {
    var edges=[],seen={};
    for(var i=0;i<points.length;i++) {
        var a=points[i];if(a.layer!==1)continue;
        var nearest=-1,distance=Infinity;
        for(var j=i%3;j<points.length;j+=3) {
            var b=points[j];if(i===j || b.layer!==1)continue;
            var dx=a.x-b.x,dy=a.y-b.y,dz=a.z-b.z,d=dx*dx+dy*dy+dz*dz;
            if(d<distance){nearest=j;distance=d}
        }
        if(nearest<0 || distance>.16)continue;
        var lo=Math.min(i,nearest),hi=Math.max(i,nearest),key=lo+':'+hi;
        if(!seen[key]){seen[key]=true;edges.push(lo,hi)}
    }
    return new Int32Array(edges);
}
