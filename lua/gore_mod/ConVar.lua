--main options
CreateConVar("goremod_gib_variation", "0", FCVAR_ARCHIVE, "Gib models: 0 = Original, 1 = Fallout, 2 = Zippy, 3 = active Gib Editor list.", 0, 3)
CreateConVar("goremod_gap_variation", "0", FCVAR_ARCHIVE, "Gap models: 0 = Original, 1 = Zippy, 2 = active Gib Editor list.", 0, 2)
CreateConVar("goremod_custom_gap_variation", "1", FCVAR_ARCHIVE, "Randomize matching wound caps in the active custom list.", 0, 1)
CreateConVar("goremod_gap_damage_variation", "1", FCVAR_ARCHIVE, "Select custom wound caps using their damage range and type rules.", 0, 1)
CreateConVar("goremod_enable", "1", FCVAR_ARCHIVE, "Disable Lambda Gore.")
CreateConVar("goremod_can_gib_only_npc_corpse", "0", FCVAR_ARCHIVE, "Disable gore to only ragdolls spawned by NPCs/nextbots/players.")
CreateConVar("goremod_can_gib_ragdoll", "1", FCVAR_ARCHIVE, "After you kill the NPC, you can't destroy the body, this can help with performance when there's a lot going on.")
CreateConVar("goremod_npc_explode_type", "1", FCVAR_ARCHIVE, "goremod_npc_explode_type")
CreateConVar("goremod_killshot_dismember_ratio", "0.5", FCVAR_ARCHIVE, "the higher this is, the harder it is to dismember with a killshot")

--_multipliers
CreateConVar("goremod_bullet_damage_multiplier", "1", FCVAR_ARCHIVE, "Bullet and buckshot damage multiplier for ragdoll dismemberment", 0, 10)
CreateConVar("goremod_blast_damage_multiplier", "1", FCVAR_ARCHIVE, "Explosion damage multiplier for ragdoll dismemberment", 0, 10)
CreateConVar("goremod_crush_damage_multiplier", "1", FCVAR_ARCHIVE, "Crush damage multiplier for ragdoll dismemberment (0 disables crush gore damage)", 0, 10)
CreateConVar("goremod_limb_health_multiplier", "1", FCVAR_ARCHIVE, "goremod_limb_health_multiplier")
CreateConVar("goremod_root_bone_health_multiplier", "1", FCVAR_ARCHIVE, "goremod_root_bone_health_multiplier")


CreateConVar("goremod_DMG_CRUSH_slice_ragdoll", "1", FCVAR_ARCHIVE, "goremod_DMG_CRUSH_slice_ragdoll")
CreateConVar("goremod_Disable_ragdoll_colision", "1", FCVAR_ARCHIVE, "goremod_Disable_ragdoll_colision")
CreateConVar("goremod_gib_fade_time", "67", FCVAR_ARCHIVE, "goremod_gib_fade_time") 
CreateConVar("goremod_gibs_clientside", "0", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Create small visual gibs on clients instead of server entities.", 0, 1)
CreateConVar("goremod_sliced_ragdoll_fade_time", "30", FCVAR_ARCHIVE, "goremod_sliced_ragdoll_fade_time")
CreateConVar("goremod_ragdoll_has_gap_models", "1", FCVAR_ARCHIVE, "goremod_ragdoll_has_gap_models") 
CreateConVar("goremod_limb_falling_off_when_dismembering_chance", "50", FCVAR_ARCHIVE, "goremod_limb_falling_off_when_dismembering_chance")

CreateConVar("goremod_sliced_ragdoll_limit", "25", FCVAR_ARCHIVE, "goremod_sliced_ragdoll_limit")
CreateConVar("goremod_gib_limit", "500", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Maximum physical gore chunks on the server, or per client in clientside mode.", 0, 6700)

CreateConVar("goremod_blood", "1", FCVAR_ARCHIVE, "goremod_blood")

CreateConVar("goremod_cannibalism", "1", FCVAR_ARCHIVE, "goremod_cannibalism")
CreateConVar("goremod_debug", "0", FCVAR_ARCHIVE, "goremod_debug")
CreateConVar("goremod_live_dismenber_EXPEREMENTAL", "0", FCVAR_ARCHIVE, "goremod_live_dismenber_EXPEREMENTAL")
CreateConVar("goremod_burned_corpse_effect_EXPEREMENTAL", "0", FCVAR_ARCHIVE, "goremod_burned_corpse_effect_EXPEREMENTAL")
CreateConVar("goremod_dissolve_efect_EXPEREMENTAL", "0", FCVAR_ARCHIVE, "goremod_dissolve_efect_EXPEREMENTAL")
CreateConVar("goremod_acid_efect_EXPEREMENTAL", "0", FCVAR_ARCHIVE, "goremod_acid_efect_EXPEREMENTAL")
CreateConVar("goremod_sawblade_slice_EXPEREMENTAL", "0", FCVAR_ARCHIVE, "goremod_sawblade_slice_EXPEREMENTAL")
CreateConVar("goremod_rd_bridge_enable", "0", FCVAR_ARCHIVE, "Enable gore effects on Ragdoll Death player ragdolls")

-- Core ConVars (Server-side, replicated to clients)
CreateConVar("goremod_blood_stream_reps_multiplier", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY}, "Multiplier for blood stream particle count (duration)")
CreateConVar("goremod_blood_sound_volume", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Blood sound volume")
CreateConVar("goremod_squirt_sound_volume", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Squirt sound volume")
CreateConVar("goremod_blood_do_decal", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Blood_do_decal")

-- NEW ConVars for customization (Server-side, replicated to clients)
CreateConVar("goremod_stream_size", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY}, "Size multiplier for blood streams (0.5 = half, 2 = double)")
CreateConVar("goremod_stream_force", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY}, "Force multiplier for blood streams (supports decimals like 0.5, 1.5, 2.3)")
CreateConVar("goremod_stream_spread", "5", {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY}, "Spread/FOV angle for blood streams in degrees (0 = straight line, 15 = wide spray)")
CreateConVar("goremod_stream_density", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY}, "Frequency of blood spurts (0.1 = very frequent, 5 = slow/rare)")

-- Pro renderer / performance controls. These are replicated so the client
-- can render the same gore setup without duplicating server state.
CreateConVar("goremod_client_limb_shadows", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Enable shadows for clientside gore limbs.")
CreateConVar("goremod_client_limb_max", "32", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Maximum clientside limb models per player.")
CreateConVar("goremod_client_limb_distance", "2500", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Maximum distance for clientside limb rendering.")
CreateConVar("goremod_client_limb_debug", "0", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Show clientside limb renderer debug information.")
CreateConVar("goremod_gib_blood_impulse", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Apply a small extra impulse to detached gore.")


