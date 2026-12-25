name = "万物等价 · 生存版"
description = "二本解锁等价转换台。靠近后按 F6。学习消耗一件，分解返还八成，兑换消耗全价。每人独立存档。"
author = "Local"
version = "0.1.0"
api_version = 10
dst_compatible = true
all_clients_require_mod = true
client_only_mod = false
server_only_mod = false
configuration_options = {
    {name="key",label="打开转换台",options={
        {description="F6",data="KEY_F6"},{description="F7",data="KEY_F7"},
        {description="F8",data="KEY_F8"}}, default="KEY_F6"}
}
