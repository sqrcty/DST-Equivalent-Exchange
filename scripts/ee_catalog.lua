-- Only plain, stackable resources. Prices in EMC; accounts use fifths.
local rows = {
    {"cutgrass",1}, {"twigs",1}, {"log",2}, {"pinecone",2}, {"cutreeds",8},
    {"rocks",4}, {"flint",4}, {"nitre",12}, {"goldnugget",24}, {"marble",16},
    {"charcoal",6}, {"slurtleslime",12}, {"poop",4}, {"guano",8}, {"mosquitosack",8},
    {"silk",16}, {"spidergland",12}, {"stinger",6}, {"beefalowool",12}, {"beardhair",12},
    {"houndstooth",16}, {"pigskin",32}, {"tentaclespots",48}, {"coontail",32}, {"boneshard",12},
}
local prices = {}
for _, row in ipairs(rows) do
    assert(not prices[row[1]])
    prices[row[1]] = row[2]
end
return {rows=rows, prices=prices}
