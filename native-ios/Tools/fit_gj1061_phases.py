"""Reproducible phase-only fit to Dreizler et al. 2025, Table 5.
https://arxiv.org/html/2504.10926v1
Requires numpy and scipy. Independent approximate model; not D5 N-body refit.
"""
import numpy as np
from scipy.optimize import least_squares
from io import StringIO

data = """2460219.807560 -3.19 .25
2460221.745203 .28 .20
2460222.708672 .09 .23
2460226.705382 -.14 .28
2460230.810344 1.78 .22
2460231.825679 -3.73 .39
2460232.751602 -4.36 .20
2460234.771253 -2.43 .19
2460236.852844 2.16 .26
2460237.848172 -1.15 .23
2460238.666073 -3 .25
2460242.801023 5.04 .23
2460243.777991 3.06 .22
2460259.611585 -.90 .25
2460260.715458 -3.16 .23
2460261.666437 -.36 .31
2460262.626243 3.01 .28
2460266.750041 -.10 .22
2460267.658058 1.49 .21
2460268.589569 5.30 .25
2460271.632952 1.28 .30
2460272.575315 -.38 .27
2460298.592932 -.96 .28
2460299.562949 -2.90 .28
2460300.575416 .45 .24
2460301.566125 2.26 .26"""
t,y,err=np.loadtxt(StringIO(data)).T
t-=2460260
p=np.array([3.2073,6.6821,13.066])
e=np.array([.05,.02,.04])
K=np.array([1.83,2.32,1.63])
w=np.arctan2([.15,-.06,.08],[-.13,-.08,-.11])
def model(params,t):
    M=(params[:3][None,:]-w+2*np.pi*t[:,None]/p+np.pi)%(2*np.pi)-np.pi
    E=M.copy()
    for _ in range(8):
        E-=(E-e*np.sin(E)-M)/(1-e*np.cos(E))
    f=np.arctan2(np.sqrt(1-e*e)*np.sin(E),np.cos(E)-e)
    return np.sum(K*(np.cos(f+w)+e*np.cos(w)),axis=1)+params[3]+params[4]*t/40
if __name__ == "__main__":
    rng=np.random.default_rng(13)
    sig=np.sqrt(err**2+.6**2)
    best=min((least_squares(lambda x:(model(x,t)-y)/sig,np.r_[rng.uniform(-np.pi,np.pi,3),0.,0.]) for _ in range(80)),key=lambda r:np.sum(r.fun*r.fun))
    print("In-sample RMS (m/s):",np.sqrt(np.mean((model(best.x,t)-y)**2)))
    print("Mean anomaly (deg):",np.degrees(best.x[:3]-w)%360)
    print("Planet omega (deg):",(np.degrees(w)+180)%360)
