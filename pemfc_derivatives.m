function [dTdt, dsdt, Vstack] = pemfc_derivatives(I, vair, T, s)
% PEMFC 温度-湿度非线性微分方程（从 Tf.m 提取）
% 输入: I=电流(A), vair=空气流量(无纲量), T=温度(K), s=湿度(0~1)
% 输出: dTdt=温度导数, dsdt=湿度导数, Vstack=堆电压(V)

%% 系统常数
Cpfc=1260; mfc=0.3; rouair=1.184; Cpair=1012; Ainlet=8.5e-3;
Eth=1.23; ncell=20; ioref=5e-3; apha=0.3; deltaG=66;
Aopt=118; sopt=0.165; Ageo=22.5e-4; Rohm=0.1; Eeff=0.5;
Keff=1e-14; roul=970; miul=3.52e-4; o=0.0625;
ddiff=0.4e-3; dcl=0.01e-3; Ksorp=360; Kevap=8.6e5;
p0=1.196e11; Ea=0.449; kB=8.617e-5; Tamb=298; Pv=2380; Apore=2e7;

%% 中间系数
K1 = Eth * ncell / mfc / Cpfc;
K11 = 1 / mfc / Cpfc;
K2 = rouair * Ainlet * Cpair / mfc / Cpfc;
K3 = 1.8e-2 / 2 / 96485 / Ageo / Eeff / dcl / roul / Ksorp;
K4 = Kevap * 1.8e-2 / 8.314 / Apore / Eeff / dcl / roul / Ksorp;
K5 = ncell * 8.314 / apha / 2 / 96485;
K6 = ncell * Rohm;
K7 = ncell * Eth;

%% 非线性项计算

% (1) 蒸发驱动力: fp = 1/T * (psat(T) - Pv)
psat = p0 * exp(-Ea / (kB * T));          % 饱和蒸气压
fp   = (psat - Pv) / T;                   % 蒸发驱动力

% (2) 水扩散项 fd
s_safe = max(s, 1e-6);                    % 防止负值
poly_term = 1.42 - 4.24*s_safe + 3.79*s_safe^2;
fd = o * 0.01745 * sqrt(Eeff * Keff) * s_safe^3 * (roul / miul) ...
     * poly_term * s_safe / ddiff / Eeff / dcl / roul / Ksorp;

% (3) 交换电流密度 i0
conc_term = max(1 - (sopt - s_safe)/sopt, 1e-6);
temp_term = exp(-deltaG/8.314/298 * (1 - T/298));
i0AECD = ioref * sqrt(0.21) * Aopt * conc_term^(1/3) * temp_term;

% (4) 堆电压 V_stack (Tafel方程)
i0AECD = max(i0AECD, 1e-12);
fa = log(I / Ageo / i0AECD);
Vstack = K7 - K6*I - K5*T*fa;
Vstack = max(Vstack, 0);

%% ===== 温度微分方程 dT/dt =====
% dT/dt = 产热 - 输出电能 + 散热
% 产热:  K1 * I
% 输出:  -K11 * I * Vstack
% 散热:  K2 * (Tamb - T) * vair
dTdt = K1*I - K11*I*Vstack + K2*(Tamb - T)*vair;

%% ===== 湿度微分方程 ds/dt =====
% ds/dt = 产水 - 蒸发失水 - 扩散排水
% 产水:  K3 * I
% 蒸发:  -K4 * fp * s
% 扩散:  -fd
dsdt = K3*I - K4*fp*s_safe - fd;

end
