import EditorCore
import Engine
import Foundation

/// Warning-free `.ability` files to copy or adapt (`ability.examples`, `ability.new {example}`).
public enum AbilityExamples {
    public struct Example: Codable, Equatable, Sendable {
        public var name: String
        public var about: String
        public var ability: AbilityDefinition
    }

    public static var all: [Example] {
        let chilled = AuraDefinition(id: "chilled", name: "Chilled", description: "Movement slowed by 50%.", duration: 8, dispelType: "magic",
                                     modifiers: [AuraModifier(stat: "moveSpeed", kind: .percent, value: -50)], crowdControl: .slow)
        return [
            Example(name: "Frost Bolt", about: "A 1.5 s cast that launches a bolt (20 m/s) dealing frost damage scaled by spell power and slowing the target by 50% for 8 s (a magic debuff, slow diminishing returns). Rank 2 at level 10 hits harder.",
                    ability: AbilityDefinition(name: "Frost Bolt", description: "Launches a bolt of frost at the enemy, damaging and slowing it.",
                                               school: "frost", cost: [AbilityCost(pool: "mana", amount: 20)], castTime: 1.5, range: 30,
                                               projectile: AbilityProjectile(speed: 20),
                                               effects: [AbilityEffect(type: .damage, amount: 30, formula: "amount + spellPower * 0.8"), .applyAura("chilled")],
                                               auras: [chilled], ranks: [AbilityRank(level: 10, cost: [AbilityCost(pool: "mana", amount: 30)], amounts: [45])])),
            Example(name: "Corruption", about: "An instant shadow damage-over-time: 5 damage every 3 s for 15 s, one copy per caster, refreshed with the pandemic rule (up to 130%).",
                    ability: AbilityDefinition(name: "Corruption", school: "shadow", cost: [AbilityCost(amount: 10)], range: 35,
                                               effects: [.applyAura("corruption")],
                                               auras: [AuraDefinition(id: "corruption", name: "Corruption", duration: 15, period: 3,
                                                                      tick: [AbilityEffect(type: .damage, amount: 5, formula: "amount + spellPower * 0.2")],
                                                                      dispelType: "magic", refresh: .pandemic)])),
            Example(name: "Arcane Missiles", about: "A 3 s channel that fires 5 times; hits on the caster push the channel's end closer.",
                    ability: AbilityDefinition(name: "Arcane Missiles", school: "arcane", cost: [AbilityCost(amount: 25)], channel: 3, ticks: 5,
                                               range: 30, effects: [.damage(8)])),
            Example(name: "Blizzard", about: "A ground-targeted 4 s channel: 4 waves of frost damage to every enemy within 4 m of the aimed point, each applying Chilled.",
                    ability: AbilityDefinition(name: "Blizzard", school: "frost", cost: [AbilityCost(amount: 40)], channel: 4, ticks: 4, range: 30,
                                               targeting: AbilityTargeting(type: .ground, radius: 4), effects: [.damage(6), .applyAura("chilled")],
                                               auras: [chilled])),
            Example(name: "Cone of Cold", about: "An instant 90° cone, 8 m long: frost damage and Chilled on every enemy in front.",
                    ability: AbilityDefinition(name: "Cone of Cold", school: "frost", cost: [AbilityCost(amount: 30)], cooldown: 10, range: 8,
                                               targeting: AbilityTargeting(type: .cone, angle: 90), effects: [.damage(15), .applyAura("chilled")],
                                               auras: [chilled])),
            Example(name: "Counterspell", about: "Off the global cooldown: interrupts the target's cast and locks that school out for 4 s. 24 s cooldown.",
                    ability: AbilityDefinition(name: "Counterspell", school: "arcane", cost: [AbilityCost(amount: 10)], cooldown: 24, gcdCategory: "none",
                                               range: 40, effects: [AbilityEffect(type: .interrupt, lockout: 4)])),
            Example(name: "Hammer of Justice", about: "A 4 s stun (melee range 10 m), with stun diminishing returns on players: 4 s, 2 s, 1 s, then immune for 18 s.",
                    ability: AbilityDefinition(name: "Hammer of Justice", school: "holy", cost: [AbilityCost(amount: 5)], cooldown: 30, range: 10,
                                               effects: [.applyAura("stun")],
                                               auras: [AuraDefinition(id: "stun", name: "Hammer of Justice", duration: 4, dispelType: "magic", crowdControl: .stun)])),
            Example(name: "Renew", about: "A heal over time on a friendly unit (yourself when none is targeted): 8 every 3 s for 12 s.",
                    ability: AbilityDefinition(name: "Renew", school: "holy", cost: [AbilityCost(amount: 15)], range: 40,
                                               targeting: AbilityTargeting(type: .friendlyUnit), effects: [.applyAura("renew")],
                                               auras: [AuraDefinition(id: "renew", name: "Renew", duration: 12, period: 3, tick: [.heal(8)], harmful: false,
                                                                      dispelType: "magic")])),
            Example(name: "Cleanse", about: "Removes a magic and a poison debuff from a friendly unit (one dispel type per effect, so two effects).",
                    ability: AbilityDefinition(name: "Cleanse", school: "holy", cost: [AbilityCost(amount: 10)], range: 40,
                                               targeting: AbilityTargeting(type: .friendlyUnit),
                                               effects: [AbilityEffect(type: .dispel, dispelType: "magic"), AbilityEffect(type: .dispel, dispelType: "poison")])),
            Example(name: "Eviscerate", about: "A finisher: needs 1+ combo points, deals 12 per point (the formula reads the comboPoints pool) and spends them. Melee range.",
                    ability: AbilityDefinition(name: "Eviscerate", school: "physical", cost: [AbilityCost(pool: "energy", amount: 35)], range: 5,
                                               requirements: [AbilityRequirement(pool: "comboPoints", min: 1, message: "Requires combo points")],
                                               effects: [AbilityEffect(type: .damage, amount: 0, formula: "comboPoints * 12"),
                                                         AbilityEffect(type: .resource, amount: -5, on: .caster, pool: "comboPoints")])),
            Example(name: "Shadowstep", about: "Teleports behind the target (needs a unit target), off the GCD with 2 charges every 20 s.",
                    ability: AbilityDefinition(name: "Shadowstep", school: "physical", cooldown: 20, charges: 2, gcdCategory: "none", range: 25,
                                               effects: [AbilityEffect(type: .teleport, distance: 1.5, to: .behindTarget)])),
            Example(name: "Summon Water Elemental", about: "A 2 s cast that summons a pet for 45 s: it follows the caster and attacks what the caster attacks (7 frost every 1.5 s).",
                    ability: AbilityDefinition(name: "Summon Water Elemental", school: "frost", cost: [AbilityCost(amount: 50)], cooldown: 60, castTime: 2,
                                               targeting: AbilityTargeting(type: .caster),
                                               effects: [AbilityEffect(type: .summon, duration: 45,
                                                                       pet: PetSettings(attackRange: 3, speed: 6, attackDamage: 7, attackInterval: 1.5,
                                                                                        attackSchool: "frost"))])),
            Example(name: "Taunt", about: "Puts you at the top of the target's threat table and makes it attack you for 3 s.",
                    ability: AbilityDefinition(name: "Taunt", school: "physical", cooldown: 8, gcdCategory: "none", range: 30,
                                               effects: [AbilityEffect(type: .taunt, duration: 3)])),
        ]
    }

    public static func named(_ name: String) -> Example? { all.first { $0.name.lowercased() == name.lowercased() } }
}
