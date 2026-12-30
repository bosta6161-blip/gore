-- Fallout gib definitions adapted from zippygoremod3_custom_gibs_fallout.lua.
-- Data only: does not replace Zippy globals or require Zippy Gore Mod.
local bones = {
    ["ValveBiped.Bip01_Head1"] = {
        -- The head spawns a skull and a small spine piece:
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/gorehead01.mdl",
                scale = 1,
            },
            {
                model = "models/mosi/fnv/props/gore/gorehead04.mdl",
                scale = 1,
            },
			{
                model = "models/mosi/fnv/props/gore/gorehead05.mdl",
                scale = 1,
            },
			{
                model = "models/mosi/fnv/props/gore/gorehead02.mdl",
                scale = 1,
            },
			{
                model = "models/mosi/fnv/props/gore/gorehead06.mdl",
                scale = 1,
            },
			{
                model = "models/mosi/fnv/props/gore/gorehead03.mdl",
                scale = 1,
            },
        },
        basic_gib_mult = 0.1,
    },
    
    ["ValveBiped.Bip01_Spine2"] = {
        -- Chest spawns ribs and a spine peice:
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/goretorso03.mdl",
                scale = 0.9,
            },
            {
                model = "models/mosi/fnv/props/gore/goretorso04.mdl",
                scale = 0.9,
            },
        },

        basic_gib_mult = 0.4,
    },
    -- Upper Arms
    ["ValveBiped.Bip01_L_UpperArm"] = {

        gibs = {
            {
                model = "models/mosi/fnv/props/gore/gorearm01.mdl",
                scale = 1,
            },       
    },
    basic_gib_mult = 0.5,
},
["ValveBiped.Bip01_R_UpperArm"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/gorearm01.mdl",
            scale = 1,
        },       
},
basic_gib_mult = 0.5,
},
-- Lower Arms
["ValveBiped.Bip01_L_Forearm"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/gorearm02.mdl",
            scale = 1,
        },
    
},
basic_gib_mult = 0.5,
},

["ValveBiped.Bip01_R_Forearm"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/gorearm02.mdl",
            scale = 1,
        },
    
},
basic_gib_mult = 0.5,
},
--Spine1
["ValveBiped.Bip01_Spine"] = {
    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goretorso02.mdl",
            scale = 1,
        },           
   
}, 
basic_gib_mult = 0.6,
},
--Upper Legs
["ValveBiped.Bip01_L_Thigh"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goreleg03.mdl",
            scale = 1,
        },           
    },
basic_gib_mult = 0.1,
},
["ValveBiped.Bip01_R_Thigh"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goreleg03.mdl",
            scale = 1,
        },           
    },
basic_gib_mult = 0.1,
},
--Lower Legs
["ValveBiped.Bip01_L_Calf"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goreleg02.mdl",
            scale = 1,
        },           
   
}, 
basic_gib_mult = 0.1,
},
["ValveBiped.Bip01_R_Calf"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goreleg02.mdl",
            scale = 1,
        },           
   
}, 
basic_gib_mult = 0.1,
},
--Feet
["ValveBiped.Bip01_L_Foot"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goreleg01.mdl",
            scale = 1,
        },           
   
}, 
basic_gib_mult = 0.1,
},
["ValveBiped.Bip01_R_Foot"] = {

    gibs = {
        {
            model = "models/mosi/fnv/props/gore/goreleg01.mdl",
            scale = 1,
        },           
   
}, 
basic_gib_mult = 0.1,
},
--Pelvis
    ["ValveBiped.Bip01_Pelvis"] = {
        -- The gut spawns something that kind of resembles intestines, and also another spine peice:
        gibs = {
            {
                model = "models/mosi/fnv/props/gore/goretorso01.mdl",
                scale = 0.9
            },
            {
                model = "models/mosi/fnv/props/gore/goretorso05.mdl",
                random_angle = true,
                random_pos = true,
                scale = {0.8, 1.2},
                count = {3, 4},
            },
        },

        basic_gib_mult = 0.35,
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
return {bones = bones, models = {"models/mosi/fnv/props/gore/meatbit01.mdl"}, scale = {1, 4}, flesh = false}
