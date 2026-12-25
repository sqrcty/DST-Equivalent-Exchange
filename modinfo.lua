name = "万物等价 · 生存版"
description = "二本解锁等价转换台。靠近后按 F6。学习消耗一件，满状态分解返还八成，兑换消耗全价。每人独立存档。"
author = "Local"
version = "0.3.0"
api_version = 10
dst_compatible = true
all_clients_require_mod = true
client_only_mod = false
server_only_mod = false
local function toggle(key,label,hover)
    return {name=key,label=label,hover=hover,default=false,options={
        {description="关闭",data=false},{description="开启",data=true}}}
end
configuration_options = {
    toggle("equipment","装备转换","允许学习、分解、兑换目录中的武器、护甲和工具。"),
    toggle("boss","Boss 专属掉落转换","专属材料及指定衍生品。相关装备还需开启装备转换。"),
    {name="key",label="打开转换台",options={
        {description="F6",data="KEY_F6"},{description="F7",data="KEY_F7"},
        {description="F8",data="KEY_F8"}}, default="KEY_F6"}
}
