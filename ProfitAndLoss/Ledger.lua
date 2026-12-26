local _, ns = ...
local Ledger = {}
ns.Ledger = Ledger

local function validNumber(value)
    return type(value) == "number" and value >= 0 and value < math.huge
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
    return session.income - session.spent
end

function Ledger.Snapshot(session)
    return {
        income = session.income, spent = session.spent,
        lastMoney = session.lastMoney,
    }
end

function Ledger.Restore(saved, money)
    if type(saved) ~= "table" or not validNumber(saved.income)
        or not validNumber(saved.spent) or not validNumber(saved.lastMoney) then
        return Ledger.New(money), 0
    end
    local session = {
        income = saved.income, spent = saved.spent, lastMoney = saved.lastMoney,
    }
    local delta = Ledger.Record(session, money)
    return session, delta
end
