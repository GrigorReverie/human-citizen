// how open each point is to the sky (and a little to the ground): gcc -O3 -march=native -fopenmp -shared -fPIC ao.c -o ao.so -lm
#include <math.h>
static int hit(const float *t, int nt, const float *o, const float *d) {
  for (int i = 0; i < nt; i++, t += 9) {
    float e1x=t[3]-t[0],e1y=t[4]-t[1],e1z=t[5]-t[2],e2x=t[6]-t[0],e2y=t[7]-t[1],e2z=t[8]-t[2];
    float px=d[1]*e2z-d[2]*e2y,py=d[2]*e2x-d[0]*e2z,pz=d[0]*e2y-d[1]*e2x,det=e1x*px+e1y*py+e1z*pz;
    if (fabsf(det)<1e-9f) continue; float inv=1.f/det,sx=o[0]-t[0],sy=o[1]-t[1],sz=o[2]-t[2],u=(sx*px+sy*py+sz*pz)*inv; if(u<0||u>1) continue;
    float qx=sy*e1z-sz*e1y,qy=sz*e1x-sx*e1z,qz=sx*e1y-sy*e1x,v=(d[0]*qx+d[1]*qy+d[2]*qz)*inv; if(v<0||u+v>1) continue;
    if ((e2x*qx+e2y*qy+e2z*qz)*inv>1e-4f) return 1; }
  return 0; }
void ao(const float *tri, int nt, const float *p, const float *n, int np, const float *dir, int nd, float *out) {
  #pragma omp parallel for schedule(dynamic,64)
  for (int i = 0; i < np; i++) { float s=0, W=0; for (int k=0;k<nd;k++) { const float *d=dir+4*k; float c=d[0]*n[3*i]+d[1]*n[3*i+1]+d[2]*n[3*i+2]; W+=d[3]; if(c<=0) continue;
      float o[3]={p[3*i]+n[3*i]*.012f,p[3*i+1]+n[3*i+1]*.012f,p[3*i+2]+n[3*i+2]*.012f}; if(!hit(tri,nt,o,d)) s+=c*d[3]; } out[i]=s/W; } }
