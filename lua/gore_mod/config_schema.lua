-- Catálogo compartilhado pelo menu e pela validação do servidor.
-- Os nomes das ConVars existentes são mantidos para preservar os configs.
LambdaGoreConfig = {}
local config = LambdaGoreConfig
config.pages = {
    {id = "general", title = "General", icon = "icon16/cog.png", description = "Gore behavior and corpse interaction."},
    {id = "ragdolls", title = "Ragdolls", icon = "icon16/user.png", description = "Ragdoll bone health and collision settings."},
    {id = "gibs", title = "Gibs", icon = "icon16/bricks.png", description = "Gib limits, lifetime and physics settings."},
    {id = "alternative_gibs", title = "Alternative Gibs", icon = "icon16/package.png", description = "Choose alternative gib packs and wound cap models for new cuts."},
    {id = "gib_editor", title = "Gib Editor", icon = "icon16/pencil.png", description = "Create and edit gib lists, body gaps and detached limb caps with a live preview."},
    {id = "blood", title = "Blood", icon = "icon16/color_wheel.png", description = "Customize blood streams, decals and sounds."},    {id = "experimental", title = "Experimental", icon = "icon16/wand.png", description = "Optional effects: check compatibility with your NPCs and addons."},
    {id = "blacklist", title = "Gap Model Blacklist", icon = "icon16/shield.png", description = "Models that do not receive gore gap or cap models."},
    {id = "presets", title = "Presets", icon = "icon16/star.png", description = "Stage a group of settings, then click Apply when ready."}
}
config.options = {}
config.byName = {}

local function Add(page, name, title, description, default, min, max, decimals, unit, choices)
    local option = {page = page, name = name, title = title, description = description,
        default = default, min = min or 0, max = max or 1, decimals = decimals or 0,
        unit = unit, choices = choices, kind = choices and "choice" or (min and "number" or "bool")}
    config.options[#config.options + 1] = option
    config.byName[name] = option
end

Add("general", "goremod_enable", "Enable Gore", "Enable gore effects and dismemberment.", 1)
Add("general", "goremod_can_gib_only_npc_corpse", "Gib NPC Corpses Only", "Restrict gore to corpses from NPCs, NextBots and supported players.", 1)
Add("general", "goremod_can_gib_ragdoll", "Gib Ragdolls", "Allow ragdolls to lose body parts after death.", 1)
Add("general", "goremod_cannibalism", "Cannibalism", "Use a serverside gib to restore 5 health points.", 1)
Add("general", "goremod_ragdoll_has_gap_models", "Ragdoll Gap Models", "Add gore gap and cap models to severed body parts.", 1)
Add("general", "goremod_killshot_dismember_ratio", "Killshot Dismember Ratio", "Higher values make killshot dismemberment harder. Zero disables it.", 0.5, 0, 2, 2, "×")
Add("general", "goremod_npc_explode_type", "NPC Explosion Type", "Gib the whole corpse, damage only limbs near the blast, or preserve it. Nearby limbs only also applies to explosions hitting existing ragdolls and preserves the torso.", 1, 1, 3, 0, nil,
    {{1, "Gib the corpse"}, {2, "Nearby limbs only"}, {3, "Preserve the corpse"}})
Add("ragdolls", "goremod_limb_health_multiplier", "Limb Health Multiplier", "Multiply the health of individual limbs and body parts.", 1, 0, 10, 2, "×")
Add("ragdolls", "goremod_crush_damage_multiplier", "Crush Damage Multiplier", "Multiply impact damage to ragdoll bones, including collisions when falling. Zero disables this gore damage. Fall damage takes priority when both types are present.", 1, 0, 10, 2, "×")
Add("ragdolls", "goremod_root_bone_health_multiplier", "Root Bone Health Multiplier", "Multiply the health of the root physics bone.", 1, 0, 10, 2, "×")
Add("ragdolls", "goremod_limb_falling_off_when_dismembering_chance", "limb falling off when dismembering chance", "limb falling off when dismembering chance", 1, 0, 100, 2, "×")
Add("ragdolls", "goremod_DMG_CRUSH_slice_ragdoll", "Crush Damage Slices Ragdolls", "Allow crush damage to slice limbs off ragdolls.", 1)
Add("ragdolls", "goremod_Disable_ragdoll_colision", "Disable Ragdoll Collision", "Use a collision group that reduces interaction with players.", 1)
Add("alternative_gibs", "goremod_gib_variation", "Gib Variation", "Choose models for new gibs. Fallout/Zippy override the active custom list; Original uses that list. Existing gibs keep their models.", 0, 0, 2, 0, nil,
    {{0, "Original Lambda Gore"}, {1, "Fallout (New Vegas)"}, {2, "Zippy Gore Mod"}})
Add("alternative_gibs", "goremod_gap_variation", "Gap Variation", "Choose wound caps for new cuts on bodies and detached limbs. Original uses Lambda caps; Custom uses the active editor list. Requires Ragdoll Gap Models.", 0, 0, 2, 0, nil,
    {{0, "Original Lambda Gore"}, {1, "Zippy Gore Mod Enhanced"}, {2, "Active Custom List"}})
Add("alternative_gibs", "goremod_custom_gap_variation", "Custom Gap Variants", "Randomize matching cap rows in the active editor list.", 1)
Add("alternative_gibs", "goremod_gap_damage_variation", "Damage-Based Gap Variants", "Use the damage ranges and damage types configured in the Gib Editor.", 1)
Add("gibs", "goremod_gibs_clientside", "Clientside Gibs", "Create small gibs with clientside physics. Visual only: they cannot be eaten or damaged.", 0)
Add("gibs", "goremod_gibs_wall_slide", "Gibs Stick to Walls", "Small gibs briefly stick to static walls, then slide down leaving blood trails.", 1)
Add("gibs", "goremod_gib_fade_time", "Gib Fade Time", "998 or 999 keeps gibs until the gib limit or map cleanup removes them.", 67, 0, 999, 0, "s")
Add("gibs", "goremod_sliced_ragdoll_fade_time", "Sliced Ragdoll Fade Time", "Zero prevents detached limbs. 998 or 999 keeps them until the limit or map cleanup.", 30, 0, 999, 0, "s")
Add("gibs", "goremod_sliced_ragdoll_limit", "Sliced Ragdoll Limit", "Remove the oldest detached ragdoll limbs when the limit is reached.", 25, 0, 128, 0)
Add("gibs", "goremod_gib_limit", "Gib Limit", "Applies to the server, or per player in clientside mode. Higher limits increase physics cost.", 500, 0, 6700, 0)
Add("gibs", "goremod_gib_blood_impulse", "Gib Blood Impulse", "Apply a small extra impulse to detached gibs.", 1)
Add("blood", "goremod_blood", "Blood Effects", "Enable blood streams from severed limbs.", 1)
Add("blood", "goremod_blood_do_decal", "Blood Decals", "Allow blood particles to leave decals on surfaces.", 1)
Add("blood", "goremod_blood_stream_reps_multiplier", "Blood Stream Repetitions Multiplier", "Multiply the number of blood stream emissions. Zero disables streams.", 1, 0, 10, 2, "×")
Add("blood", "goremod_stream_density", "Blood Stream Density", "Lower values reduce the interval between emissions, producing more frequent spurts.", 1, 0.1, 5, 2, "×")
Add("blood", "goremod_stream_force", "Blood Stream Force", "Control how far blood streams travel.", 1, 0, 5, 2, "×")
Add("blood", "goremod_stream_size", "Blood Stream Size", "Adjust blood stream thickness and decal size.", 1, 0.1, 10, 2, "×")
Add("blood", "goremod_stream_spread", "Blood Stream Spread", "Zero creates a straight stream. Higher values widen the spray.", 5, 0, 100, 0, "°")
Add("blood", "goremod_blood_sound_volume", "Blood Sound Volume", "Set the volume of blood hitting surfaces.", 1, 0, 2, 2, "×")
Add("blood", "goremod_squirt_sound_volume", "Squirt Sound Volume", "Set the volume of blood squirting sounds.", 1, 0, 2, 2, "×")
Add("experimental", "goremod_live_dismenber_EXPEREMENTAL", "Live Dismemberment", "Localized cuts at wrists, elbows, shoulders, ankles, knees and hips on compatible NPCs. Limb Health Multiplier controls resistance. Cuts persist after death. Custom crawling animations are not provided.", 0)
Add("experimental", "goremod_skeleton_EXPEREMENTAL", "Skeleton Under Flesh", "Experimental: reveal a bone-merged skeleton after dismemberment. Flesh texture normally; Charple skull only for shock; native materials for acid. Slash never reveals new bones. Requires compatible bones.", 0)
Add("experimental", "goremod_skeleton_chance", "Skeleton Chance (Other Damage)", "Chance for other damage types. Bullets and explosions use their own sliders. Fire, shock and acid remain 100%; slash is 0%. Requires Skeleton Under Flesh.", 50, 0, 100, 0, "%")
Add("experimental", "goremod_skeleton_bullet_chance", "Bullet Skeleton Chance", "Chance of revealing a skeleton after bullet or shotgun dismemberment. Requires Skeleton Under Flesh.", 50, 0, 100, 0, "%")
Add("experimental", "goremod_skeleton_explosion_chance", "Explosion Skeleton Chance", "Chance of revealing a skeleton from explosion damage, including full-body remnants. Requires Skeleton Under Flesh.", 75, 0, 100, 0, "%")
Add("experimental", "goremod_shock_death_EXPEREMENTAL", "Shock Death Effect", "NPCs killed by electric shock or the stock stunstick convulse for 3 seconds with sparks and receive the Charple texture. Their head explodes after 1.5 seconds, revealing only the skull. Includes the skull even with Skeleton Under Flesh disabled.", 0)
Add("experimental", "goremod_burned_corpse_effect_EXPEREMENTAL", "Burned Corpse Effect", "Apply a charred appearance to supported fire deaths.", 0)
Add("experimental", "goremod_dissolve_efect_EXPEREMENTAL", "Dissolve Effect", "Add an ash pile after compatible NPCs dissolve.", 0)
Add("experimental", "goremod_acid_efect_EXPEREMENTAL", "Acid Effect", "Dissolve the body and show a skeleton after acid deaths.", 0)
Add("experimental", "goremod_skeleton_partial_chance", "Partial Skeleton Chance", "Chance to hide only the end of a revealed arm or leg, leaving the rest intact. Feet stay hidden; the skull is unaffected.", 50, 0, 100, 0, "%")
Add("experimental", "goremod_sawblade_slice_EXPEREMENTAL", "Sawblade Slice", "Enable special slicing behavior for sawblade damage.", 0)
Add("experimental", "goremod_rd_bridge_enable", "Ragdoll Death Bridge", "Enable gore processing for compatible player corpses, including Ragdoll Death V2.", 0)
Add("experimental", "goremod_debug", "Debug Output", "Print damage and bone information to the server console.", 0)

config.presets = {
    {title = "Balanced", description = "Restore default gib counts and blood settings.",
        values = {goremod_blood_stream_reps_multiplier=1, goremod_stream_size=1,
            goremod_stream_force=1, goremod_stream_spread=5, goremod_stream_density=1,
            goremod_gib_limit=500, goremod_sliced_ragdoll_limit=25,goremod_limb_falling_off_when_dismembering_chance=50, goremod_killshot_dismember_ratio=0.5}},
    {title = "Performance", description = "Fewer gibs and shorter blood streams.",
        values = {goremod_blood_stream_reps_multiplier=0.5, goremod_stream_size=0.75,
            goremod_stream_force=1, goremod_stream_spread=5, goremod_stream_density=1,
            goremod_gib_limit=200, goremod_sliced_ragdoll_limit=12}},
    {title = "Cinematic", description = "More detached limbs and longer blood streams.",
        values = {goremod_blood_stream_reps_multiplier=1, goremod_stream_size=1.25,
            goremod_stream_force=1.2, goremod_stream_spread=5, goremod_stream_density=1,
            goremod_gib_limit=900,goremod_limb_falling_off_when_dismembering_chance=70,goremod_sliced_ragdoll_limit=40}},
    {title = "Chaos", description = "Easier dismemberment with large amounts of blood and gibs.",
        values = {goremod_killshot_dismember_ratio=0.25,
            goremod_blood_stream_reps_multiplier=2, goremod_stream_size=1.5, goremod_stream_force=2,
            goremod_stream_spread=20, goremod_stream_density=1, goremod_gib_limit=1500, goremod_sliced_ragdoll_limit=60}},
    {title = "Potato", description = "self explanatory",
        values = {goremod_DMG_CRUSH_slice_ragdoll = 0, goremod_blood=0, goremod_gib_limit=50, goremod_limb_falling_off_when_dismembering_chance=0,goremod_sliced_ragdoll_limit=5}},
}

-- Usado em ambos os lados. Rejeita NaN/infinito antes de limitar o valor.
function config.Normalize(name, value)
    local option = config.byName[name]
    if not option or not isnumber(value) or value ~= value or value == math.huge or value == -math.huge then return nil end
    return math.Round(math.Clamp(value, option.min, option.max), option.decimals)
end
