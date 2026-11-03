local addonName, ns = ...

local Sim = {}
ns.Sim = Sim

-- Bumped by hand whenever a rule change can alter the outcome of a run.
Sim.SIM_VERSION = 21
-- Snapshot schema version.
Sim.FMT = 9
Sim.TICK_RATE = 20
