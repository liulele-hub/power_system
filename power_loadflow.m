%% power_loadflow.m — 简单电力系统潮流计算示例
%  3节点系统，使用牛顿-拉夫逊法求解潮流

clear; clc;

%% 1. 系统参数设置
fprintf('========== 3节点电力系统潮流计算 ==========\n\n');

% 基准值
S_base = 100;   % MVA
V_base = 110;   % kV

% 节点数据： [类型(1=PQ, 2=PV, 3=平衡), P_gen(MW), Q_gen(MVar), P_load(MW), Q_load(MVar), V_init(pu)]
%                                       P_gen    Q_gen    P_load   Q_load   V_init
bus_data = [3   0.0     0.0     0.0      0.0      1.06;    % 节点1：平衡节点
            2   40.0    0.0     20.0     10.0     1.04;    % 节点2：PV节点
            1   0.0     0.0     60.0     25.0     1.00];   % 节点3：PQ节点

% 线路数据： [起始节点  终止节点  R(pu)  X(pu)  B/2(pu)]
line_data = [1   2   0.02   0.06   0.030;
             1   3   0.04   0.12   0.025;
             2   3   0.03   0.08   0.020];

n_bus = size(bus_data, 1);

%% 2. 构建导纳矩阵 Ybus
fprintf('正在构建节点导纳矩阵...\n');

Ybus = zeros(n_bus, n_bus);

for k = 1:size(line_data, 1)
    i = line_data(k, 1);
    j = line_data(k, 2);
    R = line_data(k, 3);
    X = line_data(k, 4);
    B_shunt = line_data(k, 5);

    % 支路串联导纳
    Z = R + 1j * X;
    y = 1 / Z;

    % 更新导纳矩阵
    Ybus(i, i) = Ybus(i, i) + y + 1j * B_shunt;
    Ybus(j, j) = Ybus(j, j) + y + 1j * B_shunt;
    Ybus(i, j) = Ybus(i, j) - y;
    Ybus(j, i) = Ybus(j, i) - y;
end

fprintf('导纳矩阵构建完成：\n');
for i = 1:n_bus
    fprintf('  节点 %d: G = %.3f, B = %.3f\n', i, real(Ybus(i,i)), imag(Ybus(i,i)));
end
fprintf('\n');

%% 3. 牛顿-拉夫逊法求解
fprintf('正在求解潮流...\n');

max_iter = 50;
tolerance = 1e-6;

% 初始化电压
V = bus_data(:, 6) .* exp(1j * 0);  % 幅值=初值，相角=0
theta = angle(V);
Vm = abs(V);

% 确定节点类型
pq_buses = find(bus_data(:, 1) == 1);   % PQ节点
pv_buses = find(bus_data(:, 1) == 2);   % PV节点
ref_bus  = find(bus_data(:, 1) == 3);    % 平衡节点

% 待求变量：(所有PQ+PV节点的相角) + (PQ节点的电压幅值)
n_unknown = length(pq_buses) + length(pv_buses) + length(pq_buses);

for iter = 1:max_iter
    %% 计算功率失配量
    P_calc = zeros(n_bus, 1);
    Q_calc = zeros(n_bus, 1);

    for i = 1:n_bus
        for j = 1:n_bus
            P_calc(i) = P_calc(i) + Vm(i) * Vm(j) * ...
                (real(Ybus(i,j)) * cos(theta(i) - theta(j)) + ...
                 imag(Ybus(i,j)) * sin(theta(i) - theta(j)));
            Q_calc(i) = Q_calc(i) + Vm(i) * Vm(j) * ...
                (real(Ybus(i,j)) * sin(theta(i) - theta(j)) - ...
                 imag(Ybus(i,j)) * cos(theta(i) - theta(j)));
        end
    end

    % 指定功率 (MW → pu)
    P_spec = (bus_data(:, 2) - bus_data(:, 4)) / S_base;
    Q_spec = (bus_data(:, 3) - bus_data(:, 5)) / S_base;

    dP = P_spec - P_calc;
    dQ = Q_spec - Q_calc;

    % 误差向量 (排除平衡节点)
    mismatch = [dP(pq_buses); dP(pv_buses); dQ(pq_buses)];

    if max(abs(mismatch)) < tolerance
        fprintf('  迭代收敛！迭代次数 = %d\n\n', iter);
        break;
    end

    %% 构建雅可比矩阵（简化近似）
    J = zeros(n_unknown, n_unknown);

    % dP/dtheta 子块（PQ + PV 行）
    idx_rows = [pq_buses; pv_buses];
    idx_cols = [pq_buses; pv_buses];  % 排除平衡节点的相角
    for row = 1:length(idx_rows)
        i = idx_rows(row);
        for col = 1:length(idx_cols)
            j = idx_cols(col);
            if i == j
                J(row, col) = -Q_calc(i) - imag(Ybus(i,i)) * Vm(i)^2;
            else
                J(row, col) = Vm(i) * Vm(j) * ...
                    (real(Ybus(i,j)) * sin(theta(i) - theta(j)) - ...
                     imag(Ybus(i,j)) * cos(theta(i) - theta(j)));
            end
        end
    end

    % dP/dV 子块（PQ 行）— 简化处理
    offset = length(idx_rows);
    for row = 1:length(pq_buses)
        i = pq_buses(row);
        for col = 1:length(pq_buses)
            j = pq_buses(col);
            if i == j
                J(offset + row, offset + col) = P_calc(i)/Vm(i) + real(Ybus(i,i)) * Vm(i);
            else
                J(offset + row, offset + col) = Vm(i) * ...
                    (real(Ybus(i,j)) * cos(theta(i) - theta(j)) + ...
                     imag(Ybus(i,j)) * sin(theta(i) - theta(j)));
            end
        end
    end

    % 求解修正量
    dx = J \ mismatch;

    % 更新变量
    for k = 1:length(idx_rows)
        i = idx_rows(k);
        theta(i) = theta(i) + dx(k);
    end
    for k = 1:length(pq_buses)
        i = pq_buses(k);
        Vm(i) = Vm(i) + dx(offset + k);
    end

    V = Vm .* exp(1j * theta);
end

%% 4. 输出结果
fprintf('========== 潮流计算结果 ==========\n');
fprintf('%-6s %-10s %-10s %-10s %-10s\n', '节点', '|V|(pu)', '|V|(kV)', '相角(deg)', '类型');
fprintf('-----------------------------------------------\n');

type_labels = {'PQ', 'PV', '平衡'};

for i = 1:n_bus
    fprintf('%-6d %-10.4f %-10.2f %-10.2f %-10s\n', ...
        i, Vm(i), Vm(i) * V_base, rad2deg(theta(i)), ...
        type_labels{bus_data(i, 1)});
end

fprintf('\n');

%% 5. 线路功率计算
fprintf('========== 线路潮流 ==========\n');
fprintf('%-10s %-12s %-12s %-12s %-12s\n', '线路', 'P_from(MW)', 'Q_from(MVar)', 'P_to(MW)', 'Q_to(MVar)');
fprintf('--------------------------------------------------------\n');

for k = 1:size(line_data, 1)
    i = line_data(k, 1);
    j = line_data(k, 2);
    R = line_data(k, 3);
    X = line_data(k, 4);
    B = line_data(k, 5);

    Z = R + 1j * X;
    y = 1 / Z;

    % Iij = (Vi - Vj) * y + Vi * jB
    I_ij = (V(i) - V(j)) * y + V(i) * 1j * B;
    I_ji = (V(j) - V(i)) * y + V(j) * 1j * B;

    S_ij = V(i) * conj(I_ij) * S_base;  % MVA
    S_ji = V(j) * conj(I_ji) * S_base;

    fprintf('节点%d→节点%d: %-12.2f %-12.2f %-12.2f %-12.2f\n', ...
        i, j, real(S_ij), imag(S_ij), real(S_ji), imag(S_ji));
end

fprintf('\n计算完成！\n');
