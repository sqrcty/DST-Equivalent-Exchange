-- Store hundredths of EMC. All prices and rates are integers.
local M = {scale=100, default=80, max=9007199254740991}

function M.rate(value,fallback)
    if type(value)=="number" and value>=1 and value<=100 and value%1==0 then
        return value
    end
    return fallback or M.default
end

-- Decimal strings survive save serializers and RPCs without narrowing.
function M.encode(units)
    return string.format("%.0f",units)
end

function M.display(units)
    local cents=units%M.scale
    local whole=(units-cents)/M.scale
    local digits=string.format("%02d",cents):gsub("0$","")
    return M.encode(whole).."."..digits.." EMC"
end

function M.buy(price,n)
    return price*M.scale*n
end

function M.sell(price,percent,condition)
    local full=price*percent
    if not condition or condition>=1 then return full end
    -- GetPercent is supplied by the game. Quantize once before pricing.
    local ppm=math.floor(math.max(0,condition)*1000000+0.5)
    return math.floor(full*ppm/1000000)
end
return M
