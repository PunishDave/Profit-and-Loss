local _, ns = ...
local Ledger = {}
ns.Ledger = Ledger

local function validNumber(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

function Ledger.New(money, now)
    return { income = 0, spent = 0, lastMoney = money, elapsed = 0, startedAt = now }
end

function Ledger.Record(session, money)
    local delta = money - session.lastMoney
    if delta > 0 then
        session.income = session.income + delta
    elseif delta < 0 then
        session.spent = session.spent - delta
    end
    session.lastMoney = money
end

function Ledger.Elapsed(session, now)
    return session.elapsed + math.max(0, now - session.startedAt)
end

function Ledger.Net(session)
    return session.income - session.spent
end

function Ledger.Rate(session, now)
    local elapsed = Ledger.Elapsed(session, now)
    if elapsed < 1 then return 0 end
    local rate = Ledger.Net(session) * 3600 / elapsed
    -- Round towards zero, including losses.
    return rate < 0 and math.ceil(rate) or math.floor(rate)
end

function Ledger.Snapshot(session, now)
    return {
        income = session.income, spent = session.spent,
        lastMoney = session.lastMoney, elapsed = Ledger.Elapsed(session, now),
    }
end

function Ledger.Restore(saved, money, now)
    if type(saved) ~= "table" or not validNumber(saved.income)
        or not validNumber(saved.spent) or not validNumber(saved.lastMoney)
        or not validNumber(saved.elapsed) then
        return Ledger.New(money, now)
    end
    local session = {
        income = saved.income, spent = saved.spent, lastMoney = saved.lastMoney,
        elapsed = saved.elapsed, startedAt = now,
    }
    Ledger.Record(session, money)
    return session
end
