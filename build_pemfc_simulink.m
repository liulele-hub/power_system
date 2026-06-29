%% build_pemfc_simulink.m — PEMFC 温度-湿度 Simulink 模型自动生成
% 对应 Tf.m 的 2 状态非线性微分方程
% 运行: 在 MATLAB 中执行此脚本 → 自动生成 .slx 模型文件

clear; clc; close all;

%% ============================================================
%% 1. 模型名称和初始化
%% ============================================================
model_name = 'pemfc_thermal_humidity';
fprintf('[1/5] 初始化模型: %s\n', model_name);

if bdIsLoaded(model_name)
    close_system(model_name, 0);
end
new_system(model_name);

%% ============================================================
%% 2. 注入工作区参数（模型运行时从 Base Workspace 读取）
%% ============================================================
fprintf('[2/5] 注入物理参数到工作区...\n');

assignin('base', 'Cpfc',  1260);
assignin('base', 'mfc',   0.3);
assignin('base', 'rouair', 1.184);
assignin('base', 'Cpair', 1012);
assignin('base', 'Ainlet', 8.5e-3);
assignin('base', 'Eth',   1.23);
assignin('base', 'ncell', 20);
assignin('base', 'ioref', 5e-3);
assignin('base', 'apha',  0.3);
assignin('base', 'deltaG', 66);
assignin('base', 'Aopt',  118);
assignin('base', 'sopt',  0.165);
assignin('base', 'Ageo',  22.5e-4);
assignin('base', 'Rohm',  0.1);
assignin('base', 'pO2',   0.21);
assignin('base', 'Eeff',  0.5);
assignin('base', 'Keff',  1e-14);
assignin('base', 'roul',  970);
assignin('base', 'miul',  3.52e-4);
assignin('base', 'o',     0.0625);
assignin('base', 'thta',  91);
assignin('base', 'ddiff', 0.4e-3);
assignin('base', 'Vcl',   2.25e-8);
assignin('base', 'dcl',   0.01e-3);
assignin('base', 'Ksorp', 360);
assignin('base', 'Kevap', 8.6e5);
assignin('base', 'p0',    1.196e11);
assignin('base', 'Ea',    0.449);
assignin('base', 'kB',    8.617e-5);
assignin('base', 'Pamb',  1.013e5);
assignin('base', 'Tamb',  298);
assignin('base', 'Pv',    2380);
assignin('base', 'Apore', 2e7);

% 初始状态
assignin('base', 'T_init', 319.373);  % 初始温度 (K)
assignin('base', 's_init', 0.0698);   % 初始湿度

%% ============================================================
%% 3. 搭建顶层模块
%% ============================================================
fprintf('[3/5] 放置模块...\n');

% -------- 电流信号 I --------
% t=0s: I=4A, t=500s: I阶跃到5A
add_block('simulink/Sources/Step', [model_name '/I_step_4A']);
set_param([model_name '/I_step_4A'], ...
    'Time',   '0', ...
    'Before', '0', ...
    'After',  '4');

add_block('simulink/Sources/Step', [model_name '/I_step_5A']);
set_param([model_name '/I_step_5A'], ...
    'Time',   '500', ...
    'Before', '0', ...
    'After',  '1');   % 4+1 = 5A

add_block('simulink/Math Operations/Add', [model_name '/I_current']);
set_param([model_name '/I_current'], 'Inputs', '++');

% -------- 空气流量信号 v_air --------
% t=0s: v=0.3, t=1000s: v阶跃到0.4
add_block('simulink/Sources/Step', [model_name '/vair_step_03']);
set_param([model_name '/vair_step_03'], ...
    'Time',   '0', ...
    'Before', '0', ...
    'After',  '0.3');

add_block('simulink/Sources/Step', [model_name '/vair_step_04']);
set_param([model_name '/vair_step_04'], ...
    'Time',   '1000', ...
    'Before', '0', ...
    'After',  '0.1');   % 0.3+0.1 = 0.4

add_block('simulink/Math Operations/Add', [model_name '/v_air']);
set_param([model_name '/v_air'], 'Inputs', '++');

% -------- PEMFC 核心子系统 --------
add_block('simulink/Ports & Subsystems/Subsystem', ...
    [model_name '/PEMFC_Model']);

% -------- 输出仪表 --------
add_block('simulink/Sinks/Scope', [model_name '/T_Scope']);
set_param([model_name '/T_Scope'], 'Name', '温度T(K)');

add_block('simulink/Sinks/Scope', [model_name '/s_Scope']);
set_param([model_name '/s_Scope'], 'Name', '湿度 s');

add_block('simulink/Sinks/Display', [model_name '/V_display']);
set_param([model_name '/V_display'], 'Name', 'V_stack(V)');

% -------- 数据导出 --------
add_block('simulink/Sinks/To Workspace', [model_name '/T_out']);
set_param([model_name '/T_out'], 'VariableName', 'T_sim');

add_block('simulink/Sinks/To Workspace', [model_name '/s_out']);
set_param([model_name '/s_out'], 'VariableName', 's_sim');

add_block('simulink/Sinks/To Workspace', [model_name '/V_out']);
set_param([model_name '/V_out'], 'VariableName', 'V_sim');

add_block('simulink/Sinks/To Workspace', [model_name '/I_out']);
set_param([model_name '/I_out'], 'VariableName', 'I_sim');

%% ============================================================
%% 4. 搭建子系统 PEMFC_Model 内部
%% ============================================================
fprintf('[4/5] 搭建子系统内部...\n');

subsys = [model_name '/PEMFC_Model'];

% 清空子系统默认端口
lines = find_system(subsys, 'FindAll', 'on', 'type', 'line');
delete(lines);
blocks = find_system(subsys, 'SearchDepth', 1, 'type', 'block');
for i = 1:length(blocks)
    if ~strcmp(blocks{i}, subsys)
        delete_block(blocks{i});
    end
end

% --- 输入端口 ---
add_block('simulink/Sources/In1', [subsys '/I_in']);
set_param([subsys '/I_in'], 'Port', '1');

add_block('simulink/Sources/In1', [subsys '/vair_in']);
set_param([subsys '/vair_in'], 'Port', '2');

% --- 输出端口 ---
add_block('simulink/Sinks/Out1', [subsys '/T_out']);
set_param([subsys '/T_out'], 'Port', '1');

add_block('simulink/Sinks/Out1', [subsys '/s_out']);
set_param([subsys '/s_out'], 'Port', '2');

add_block('simulink/Sinks/Out1', [subsys '/V_out']);
set_param([subsys '/V_out'], 'Port', '3');

% --- MATLAB Function 模块 (核心非线性计算) ---
add_block('simulink/User-Defined Functions/MATLAB Function', ...
    [subsys '/derivative_calc']);
set_param([subsys '/derivative_calc'], 'Position', [200, 50, 450, 250]);

% --- 积分器 ---
add_block('simulink/Continuous/Integrator', [subsys '/Integ_T']);
set_param([subsys '/Integ_T'], ...
    'InitialCondition', '319.373', ...
    'Position', [550, 80, 590, 130]);

add_block('simulink/Continuous/Integrator', [subsys '/Integ_s']);
set_param([subsys '/Integ_s'], ...
    'InitialCondition', '0.0698', ...
    'Position', [550, 200, 590, 250]);

% --- 子系统内部布线 ---
add_line(subsys, 'I_in/1',    'derivative_calc/1', 'autorouting', 'smart');
add_line(subsys, 'vair_in/1',  'derivative_calc/2', 'autorouting', 'smart');
add_line(subsys, 'Integ_T/1',  'derivative_calc/3', 'autorouting', 'smart');
add_line(subsys, 'Integ_s/1',  'derivative_calc/4', 'autorouting', 'smart');

add_line(subsys, 'derivative_calc/1', 'Integ_T/1', 'autorouting', 'smart');
add_line(subsys, 'derivative_calc/2', 'Integ_s/1', 'autorouting', 'smart');

add_line(subsys, 'Integ_T/1', 'T_out/1', 'autorouting', 'smart');
add_line(subsys, 'Integ_s/1', 's_out/1', 'autorouting', 'smart');
add_line(subsys, 'derivative_calc/3', 'V_out/1', 'autorouting', 'smart');

%% ============================================================
%% 5. 顶层连线
%% ============================================================
fprintf('[5/5] 顶层连线 + 保存...\n');

add_line(model_name, 'I_step_4A/1',  'I_current/1', 'autorouting', 'smart');
add_line(model_name, 'I_step_5A/1',  'I_current/2', 'autorouting', 'smart');
add_line(model_name, 'I_current/1',  'PEMFC_Model/1', 'autorouting', 'smart');

add_line(model_name, 'vair_step_03/1', 'v_air/1', 'autorouting', 'smart');
add_line(model_name, 'vair_step_04/1', 'v_air/2', 'autorouting', 'smart');
add_line(model_name, 'v_air/1',        'PEMFC_Model/2', 'autorouting', 'smart');

% 子系统输出 → 示波器 + 数据导出
add_line(model_name, 'PEMFC_Model/1', 'T_Scope/1', 'autorouting', 'smart');
add_line(model_name, 'PEMFC_Model/1', 'T_out/1',   'autorouting', 'smart');
add_line(model_name, 'PEMFC_Model/2', 's_Scope/1', 'autorouting', 'smart');
add_line(model_name, 'PEMFC_Model/2', 's_out/1',   'autorouting', 'smart');
add_line(model_name, 'PEMFC_Model/3', 'V_out/1',   'autorouting', 'smart');

add_line(model_name, 'I_current/1', 'I_out/1', 'autorouting', 'smart');

% --- 配置求解器 ---
set_param(model_name, ...
    'Solver',  'ode45', ...
    'StopTime','2000', ...
    'MaxStep', '0.5', ...
    'RelTol',  '1e-6');

% --- 保存模型 ---
save_system(model_name);

%% ============================================================
%% 6. 注入 MATLAB Function 代码（通过 Stateflow API）
%% ============================================================
try
    % 获取 MATLAB Function 的 Stateflow 对象
    chart_path = [subsys '/derivative_calc'];

    % 使用 eml 块 API 设置脚本
    eml_obj = get_param(chart_path, 'Object');

    % 读取 pemfc_derivatives.m 的内容并注入到模块中
    fcn_file = fullfile(fileparts(mfilename('fullpath')), 'pemfc_derivatives.m');
    if exist(fcn_file, 'file')
        fcn_code = fileread(fcn_file);

        % 使用 Stateflow API
        rt = sfroot;
        % 找到本模型
        machine = rt.find('-isa', 'Stateflow.Machine', 'Name', model_name);
        if isempty(machine)
            % 模型尚未被 Stateflow 识别，先打开
            open_system(model_name);
            machine = rt.find('-isa', 'Stateflow.Machine', 'Name', model_name);
        end

        if ~isempty(machine)
            charts = machine.find('-isa', 'Stateflow.EMChart');
            if ~isempty(charts)
                chart = charts(end);  % 取最后一个（通常是刚创建的）
                chart.Script = fcn_code;
                fprintf('   ✓ MATLAB Function 代码注入成功\n');
            end
        end
    end

    save_system(model_name);
catch ME
    fprintf('   ! MATLAB Function 代码自动注入失败: %s\n', ME.message);
    fprintf('   ! 请手动操作：\n');
    fprintf('   !   1. 在 Simulink 中打开模型\n');
    fprintf('   !   2. 双击 PEMFC_Model/derivative_calc 模块\n');
    fprintf('   !   3. 将 pemfc_derivatives.m 的内容复制进去\n');
end

%% ============================================================
%% 完成
%% ============================================================
fprintf('\n');
fprintf('========================================\n');
fprintf('  ✓ Simulink 模型构建完成！\n');
fprintf('      模型: %s.slx\n', model_name);
fprintf('========================================\n');
fprintf('\n');
fprintf('  ┌──────────────────────────────┐\n');
fprintf('  │  仿真时间线                   │\n');
fprintf('  │  t=0~500s    I=4, v=0.3      │\n');
fprintf('  │  t=500~1000s I=5, v=0.3  ⚡  │\n');
fprintf('  │  t=1000~2000s I=5, v=0.4 💨 │\n');
fprintf('  └──────────────────────────────┘\n');
fprintf('\n');
fprintf('  使用步骤:\n');
fprintf('    open_system(''%s'')       → 打开模型\n', model_name);
fprintf('    sim(''%s'')               → 运行仿真\n', model_name);
fprintf('    plot(T_sim.time, T_sim.data-273.15)  → 画温度曲线(℃)\n');
