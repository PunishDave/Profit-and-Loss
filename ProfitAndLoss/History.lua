local _, ns = ...
local History = {}
ns.History = History
local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

function History.Key(day)
    return string.format("%04d-%02d-%02d", day.year, day.month, day.monthDay)
end

local function validAmount(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

-- Keep exactly seven calendar dates, including zero-activity days. Let the
-- client's calendar handle month/year boundaries and daylight saving time.
function History.Roll(saved, today)
    saved = type(saved) == "table" and saved or {}
    local history, days = {}, {}
    for offset = 0, 6 do
        local day = C_DateAndTime.AdjustTimeByDays(today, -offset)
        local key = History.Key(day)
        local entry = saved[key]
        history[key] = {
            income = type(entry) == "table" and validAmount(entry.income) and entry.income or 0,
            spent = type(entry) == "table" and validAmount(entry.spent) and entry.spent or 0,
            openingNet = type(entry) == "table" and entry.openingNet ~= nil
                and ns.Ledger.OpeningNet(entry) or nil,
        }
        days[#days + 1] = {
            key = key,
            label = offset == 0 and "Today" or (day.monthDay .. " " .. months[day.month]),
        }
    end
    return history, days
end

function History.Record(history, key, delta)
    local entry = history[key]
    if delta > 0 then entry.income = entry.income + delta end
    if delta < 0 then entry.spent = entry.spent - delta end
end

function History.Total(history)
    local total = 0
    for _, entry in pairs(history) do total = total + ns.Ledger.Net(entry) end
    return total
end

local function goldDecimal(copper)
    local value = math.floor(math.abs(copper))
    return (copper < 0 and "-" or "") .. string.format("%.0f", math.floor(value / 10000))
        .. "." .. string.format("%04d", value % 10000)
end

-- Export a snapshot without changing any stored record. Include restored net
-- separately so old repaired totals never masquerade as observed income.
function History.Export(history, days)
    local lines = { "date,income_gold,spent_gold,restored_net_gold,net_gold" }
    local income, spent, restored = 0, 0, 0
    for _, day in ipairs(days) do
        local entry = history[day.key]
        local opening = ns.Ledger.OpeningNet(entry)
        lines[#lines + 1] = table.concat({ day.key, goldDecimal(entry.income), goldDecimal(entry.spent),
            goldDecimal(opening), goldDecimal(ns.Ledger.Net(entry)) }, ",")
        income, spent, restored = income + entry.income, spent + entry.spent, restored + opening
    end
    lines[#lines + 1] = table.concat({ "TOTAL", goldDecimal(income), goldDecimal(spent),
        goldDecimal(restored), goldDecimal(restored + income - spent) }, ",")
    local filename = "ProfitAndLoss-" .. days[#days].key .. "-to-" .. days[1].key .. ".csv"
    return table.concat(lines, "\r\n") .. "\r\n", filename
end
