import pandapower as pp
import pandapower.networks as nw

# ========== 案例：IEEE 9节点系统无功电压优化 ==========

# 1. 加载标准的 IEEE 9节点测试系统
net = nw.case9()

# 2. 先算一次普通潮流
pp.runpp(net)
print("========== 优化前结果 ==========")
print(f"平均电压: {net.res_bus['vm_pu'].mean():.4f} p.u.")
print(f"电压范围: {net.res_bus['vm_pu'].min():.4f} ~ {net.res_bus['vm_pu'].max():.4f} p.u.")

# 3. 配置 OPF
# 设定电压约束范围 0.95~1.05 p.u.
for i in net.bus.index:
    net.bus.loc[i, 'min_vm_pu'] = 0.95
    net.bus.loc[i, 'max_vm_pu'] = 1.05

# 所有发电机可以调节无功（参与电压控制）
for i in net.gen.index:
    net.gen.loc[i, 'controllable'] = True

# 4. 运行最优潮流（目标：最小化有功损耗）
pp.runopp(net, verbose=2)

# 5. 查看优化结果
print("\n========== 优化后结果 ==========")
print(f"优化后平均电压: {net.res_bus['vm_pu'].mean():.4f} p.u.")
print(f"优化后电压范围: {net.res_bus['vm_pu'].min():.4f} ~ {net.res_bus['vm_pu'].max():.4f} p.u.")

print("\n各节点电压结果：")
for i in net.bus.index:
    v = net.res_bus.loc[i, 'vm_pu']
    flag = "OK" if 0.95 <= v <= 1.05 else "!!"
    print(f"  节点 {i}: {v:.4f} p.u. [{flag}]")
