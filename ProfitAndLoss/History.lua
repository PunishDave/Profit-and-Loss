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
