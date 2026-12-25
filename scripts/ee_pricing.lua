-- Resolve the server's crafting graph without running recipe callbacks or
-- recursing down arbitrary mod dependency chains. Values are whole EMC.
local P = {}
-- At most 2,000,000,000 cents per unit; also leaves room for condition ppm.
local MAX_PRICE, MAX_COUNT = 20000000, 1000000
local function positive(n,limit)
    return type(n)=="number" and n>0 and n<=limit and n%1==0
end

function P.roundUnit(total,output)
    assert(total>=0 and total%1==0 and positive(output,MAX_COUNT))
    local remainder=total%output
    return (total-remainder)/output + (2*remainder>=output and 1 or 0)
end

local function readRecipe(name,r,active)
    if type(r)~="table" or r.is_deconstruction_recipe or r.limitedamount then return end
    if r.require_special_event and (not active or not active(r.require_special_event)) then return end
    local id=r.product or r.name or name
    if id~=name or r.override_numtogive_fn then return end
    local output=r.numtogive or 1
    if type(id)~="string" or not positive(output,MAX_COUNT) then return end
    local inputs={}
    for _,key in ipairs({"ingredients","character_ingredients","tech_ingredients"}) do
        local list=r[key] or {}
        if type(list)~="table" then return end
        for _,item in pairs(list) do
            if type(item)~="table" or type(item.type)~="string" then return end
            local n=item.amount
            -- Zero means a required but unconsumed tool (e.g. Lucy).
            if n~=0 then
                if not positive(n,MAX_COUNT) then return end
                inputs[item.type]=(inputs[item.type] or 0)+n
                if inputs[item.type]>MAX_COUNT then return end
            end
        end
    end
    if next(inputs) then return {inputs=inputs,output=output} end
end

-- Use explicit stacks for both passes of Kosaraju's algorithm. Following
-- product -> ingredient edges gives sources first on the reverse pass below.
local function components(nodes,edges,reverse)
    local order,seen,groups={},{},{}
    for _,root in ipairs(nodes) do
        if not seen[root] then
            local stack={{root,0}}
            seen[root]=true
            while #stack>0 do
                local top=stack[#stack]
                top[2]=top[2]+1
                local dep=edges[top[1]][top[2]]
                if not dep then
                    order[#order+1]=top[1]
                    stack[#stack]=nil
                elseif not seen[dep] then
                    seen[dep]=true
                    stack[#stack+1]={dep,0}
                end
            end
        end
    end
    seen={}
    for i=#order,1,-1 do
        local root=order[i]
        if not seen[root] then
            local group={root}
            seen[root]=true
            local j=1
            while j<=#group do
                for _,id in ipairs(reverse[group[j]]) do
                    if not seen[id] then
                        seen[id]=true
                        group[#group+1]=id
                    end
                end
                j=j+1
            end
            groups[#groups+1]=group
        end
    end
    return groups
end

local function candidate(rule,prices)
    local total=0
    for id,n in pairs(rule.inputs) do
        local cost=prices[id]
        if not cost then return end
        total=total+cost*n
        if total>MAX_PRICE*rule.output then return end
    end
    -- A zero price would make unlimited withdrawals free.
    return math.max(1,P.roundUnit(total,rule.output)),total
end

-- Each product uses only AllRecipes[product]. Do not let transmutations,
-- skill alternatives, trades or bulk workbench recipes set the base price.
function P.solve(recipes,base,override,active)
    local prices,source,cycles,unresolved={},{},{},{}
    local surplus={}
    local rules,nodes,edges,reverse={},{},{},{}
    local function include(id)
        if not edges[id] then
            nodes[#nodes+1]=id
            edges[id],reverse[id]={},{}
        end
    end
    for id in pairs(base) do include(id) end
    local j=1
    while j<=#nodes do
        local id=nodes[j]
        local fixed=override and override[id]
        if fixed then
            assert(positive(fixed,MAX_PRICE),id)
            prices[id],source[id]=fixed,"override"
        else
            local rule=readRecipe(id,recipes[id],active)
            if rule then
                rules[id]=rule
                for dep in pairs(rule.inputs) do
                    include(dep)
                    table.insert(edges[id],dep)
                    table.insert(reverse[dep],id)
                end
            end
        end
        j=j+1
    end

    -- Price all members of a cycle from their own base values, then resolve
    -- dependent products normally. No partially resolved prices are reused.
    local groups=components(nodes,edges,reverse)
    for i=#groups,1,-1 do
        local group=groups[i]
        local first=rules[group[1]]
        local cyclic=#group>1 or (first and first.inputs[group[1]])
        if cyclic then
            table.sort(group)
            cycles[#cycles+1]=table.concat(group,",")
        end
        for _,id in ipairs(group) do
            if cyclic then
                prices[id],source[id]=base[id],"cycle"
            elseif rules[id] then
                local value,cost=candidate(rules[id],prices)
                if value and value*rules[id].output>cost then
                    surplus[id]=value*rules[id].output-cost
                end
                prices[id],source[id]=value or base[id],value and "recipe" or "fallback"
                if not value then unresolved[#unresolved+1]=id end
            elseif not prices[id] then
                prices[id],source[id]=base[id],"base"
                if not base[id] then unresolved[#unresolved+1]=id end
            end
        end
    end
    return prices,{surplus=surplus,source=source,cycles=cycles,unresolved=unresolved}
end
return P
