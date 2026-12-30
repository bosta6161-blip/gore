-- Model definitions adapted from Zippy Gore Mod Enhanced/default_gibs.lua.
-- Loaded as local data; the Zippy gameplay addon is not required.
local bones = {
["ValveBiped.Bip01_Head1"] = {
        gibs = {
            {
                model = "models/gore/Head_Eye01.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_Eye02.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_HeadBitBackLeft.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_HeadBitBackRight.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_HeadBitFrontLeft.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_HeadBitFrontRight.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_HeadBitTopLeft.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_HeadBitTopRight.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
                model = "models/gore/Head_JawLo.mdl",
                scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
	basic_gib_mult = 4,
    },
    ["ValveBiped.Bip01_Spine2"] = {
        gibs = {
            {
		model = "models/gore/UpperTorso.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
--		is_ragdoll = true,
            },
	},
        basic_gib_mult = 2,
    },
    ["ValveBiped.Bip01_Pelvis"] = {
        gibs = {
            {
		model = "models/gore/Pelvis.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
		is_ragdoll = true,
            },
        },
        {
            model = "models/red menace/mortalkombatx/gore/intestines.mdl",
            is_ragdoll = true,
        },
        basic_gib_mult = 2,
    },
    ["ValveBiped.Bip01_R_UpperArm"] = {
        gibs = {
            {
		model = "models/gore/RArm_ArmGoreUpperR.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 2,
    },
    ["ValveBiped.Bip01_R_Forearm"] = {
        gibs = {
            {
		model = "models/gore/RArm_ArmGoreLowerR.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 1,
    },
    ["ValveBiped.Bip01_R_Hand"] = {
        gibs = {
            {
		model = "models/gore/RArm_ArmGoreHandR.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 0.5,
    },
    ["ValveBiped.Bip01_L_UpperArm"] = {
        gibs = {
            {
		model = "models/gore/LArm_ArmGoreUpperL.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 2,
    },
    ["ValveBiped.Bip01_L_Forearm"] = {
        gibs = {
            {
		model = "models/gore/LArm_ArmGoreLowerL.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 1,
    },
    ["ValveBiped.Bip01_L_Hand"] = {
        gibs = {
            {
		model = "models/gore/LArm_ArmGoreHandL.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 0.5,
    },
    ["ValveBiped.Bip01_R_Thigh"] = {
        gibs = {
            {
		model = "models/gore/RLeg_MeatBit001R.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/RLeg_MeatBit002R.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/RLeg_MeatBit003R.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/RLeg_MeatBit004R.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 2,
    },
    ["ValveBiped.Bip01_R_Calf"] = {
        gibs = {
            {
		model = "models/gore/RLeg_LegPartMidR.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/RLeg_LegPartFootR002.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 1,
    },
    ["ValveBiped.Bip01_R_Foot"] = {
        gibs = {
            {
		model = "models/gore/RLeg_LegPartFootR001.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 0.5,
    },
    ["ValveBiped.Bip01_L_Thigh"] = {
        gibs = {
            {
		model = "models/gore/LLeg_MeatBit001L.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/LLeg_MeatBit002L.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/LLeg_MeatBit003L.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/LLeg_MeatBit004L.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 2,
    },
    ["ValveBiped.Bip01_L_Calf"] = {
        gibs = {
            {
		model = "models/gore/LLeg_LegPartMidL.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
            {
		model = "models/gore/LLeg_LegPartFootL002.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 1,
    },
    ["ValveBiped.Bip01_L_Foot"] = {
        gibs = {
            {
		model = "models/gore/LLeg_LegPartFootL001.mdl",
		scale = 1,
		random_angle = false,
		random_pos = false,
            },
        },
        basic_gib_mult = 0.5,
    },
--Crab

    ["HeadcrabClassic.BodyControl"] = {
      
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit01.mdl",
                random_angle = true,
                random_pos = true,
                scale = {1.4, 2.4},
                count = {3, 4},
            },
        },
        basic_gib_mult = 0,
    },

    ["HeadcrabClassic.UpperArmL_Bone"] = {
    
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HeadcrabClassic.UpperArmR_Bone"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HeadcrabClassic.ThighL_Bone"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HeadcrabClassic.ThighR_Bone"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },
    --Fastcrab

    ["HCfast.body"] = {
      
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit01.mdl",
                random_angle = true,
                random_pos = true,
                scale = {1.4, 2.4},
                count = {3, 4},
            },
        },
        basic_gib_mult = 0,
    },

    ["HCfast.arm_bone1_L"] = {
    
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCfast.arm_bone1_R"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCfast.leg_bone2_R"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCfast.leg_bone2_L"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCfast.leg_bone1_R"] = {
     
       gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCfast.leg_bone1_L"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

  --PoisonCrab

    ["HCblack.body"] = {
      
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit01.mdl",
                random_angle = true,
                random_pos = true,
                scale = {1.4, 2.4},
                count = {3, 4},
            },
        },
        basic_gib_mult = 0,
    },

    ["HCblack.arm_bone1_L"] = {
    
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCblack.arm_bone1_R"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCblack.leg_bone2_R"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCblack.leg_bone2_L"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCblack.leg_bone1_R"] = {
     
       gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

    ["HCblack.leg_bone1_L"] = {
     
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/insectbit06.mdl",
                random_angle = true,
                random_pos = true,
                scale = 1
            },
        },
        basic_gib_mult = 0,
    },

--Antlion
--god have mercy
["Antlion.Head_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_large_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegR3_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_3a.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegL3_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_3a.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegR2_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegL2_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegR1_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegL1_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.WingR_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_large_1.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.WingL_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_large_1.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.Back_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_large_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegMidR3_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_3a.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegMidL3_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_3a.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegMidR2_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegMidL2_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegMidR1_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.LegMidL1_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion.Body_Bone"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            scale = {1, 2},
            count = {3, 4},
        },
    },
    basic_gib_mult = 0,
},

--Antlion Guard
["Antlion_Guard.head"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            scale = 3
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.spine3"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            scale = 3
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.spine2"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            count = 4,
            scale = 2
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.spine1"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            count = 4,
            scale = 2
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.Body"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            count = 4,
            scale = 2
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.arm1_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.finger1_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.arm1_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.finger1_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_3.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.claw3_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_3a.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.claw3_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_3a.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.claw2_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.claw2_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_small_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.claw1_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.claw1_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.leg1_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.leg1_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.leg2_R"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},

["Antlion_Guard.leg2_L"] = {
      
    gibs = {
        {
            model = "models/gibs/antlion_gib_medium_2.mdl",
            scale = 1
        },
    },
    basic_gib_mult = 0,
},
--Hunter
["MiniStrider.low_stalk_bone"] = {
      
    gibs = {
        {
            model = "models/mosi/fnv/props/gore/robobit06.mdl",
            scale = 2,
            count = 4
        },
    },
    basic_gib_mult = 0,
},
}
return {bones = bones, models = {"models/gore/Debris_GoreDebris02.mdl", "models/gore/Debris_GoreDebris03.mdl", "models/gore/Debris_GoreDebris04.mdl"}, scale = {1, 2}, flesh = false}
