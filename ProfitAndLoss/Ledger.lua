local _, ns = ...
local Ledger = {}
ns.Ledger = Ledger

local function validNumber(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

function Ledger.ValidMoney(value)
    return validNumber(value)
end

function Ledger.OpeningNet(saved)
    local value = saved.openingNet
    if type(value) == "number" and math.abs(value) < math.huge then return value end
    return 0
end

function Ledger.New(money)
    return { income = 0, spent = 0, lastMoney = money }
end

function Ledger.Record(session, money)
    local delta = money - session.lastMoney
    if delta > 0 then
        session.income = session.income + delta
    elseif delta < 0 then
        session.spent = session.spent - delta
    end
    session.lastMoney = money
    return delta
end

function Ledger.Net(session)
    return Ledger.OpeningNet(session) + session.income - session.spent
end

function Ledger.Snapshot(session)
    return {
        income = session.income, spent = session.spent,
        lastMoney = session.lastMoney,
        openingNet = session.openingNet,
    }
end

function Ledger.Restore(saved, money)
    if type(saved) ~= "table" or not validNumber(saved.income)
        or not validNumber(saved.spent) or not validNumber(saved.lastMoney) then
        return Ledger.New(money)
    end
    local session = {
        income = saved.income, spent = saved.spent, lastMoney = money,
        openingNet = saved.openingNet ~= nil and Ledger.OpeningNet(saved) or nil,
    }
    -- Keep earned totals, but never turn a login/reload wallet difference into
    -- a transaction. The saved wallet may be old or from a damaged old release.
    return session
end
