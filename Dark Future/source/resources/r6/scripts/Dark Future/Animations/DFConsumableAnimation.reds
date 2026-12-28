// -----------------------------------------------------------------------------
// DFConsumableAnimation
// -----------------------------------------------------------------------------
//
// - Consumable animation IDs, prop and cooldown data, and the fallback FX callback.
//

module DarkFuture.Services

import DarkFuture.DelayHelper.*

private enum DFConsumableAnimType {
    Invalid = 0,
    Drugs = 1,
    DrinkSipRightHand = 2,
    DrinkChugLeftHand = 3,
    EatDrinkThinPackagedLeftHand = 4,
    EatLookDownRightHand = 5
}

public enum DFConsumableAnimSubType {
    Invalid = 0,
    EatDrinkThinPackagedLeftHand = 1,
    EatLookDownRightHand = 2,
    DrinkSipRightHand = 3,
    DrinkChugLeftHand = 4,
    HealthBooster = 5,
    Smoking = 6,
    Pills = 7,
    Inhaler = 8,
    MrWhitey = 9
}

private enum DFConsumableAnimPropType {
    Invalid = 0,
    Smoking = 1,
    MrWhitey = 2,
    PharmaceuticalLarge = 7,
    PharmaceuticalThinPackaged = 8,
    PharmaceuticalInhaler = 3,
    DrugInhaler = 4,
    HealthBooster = 5,
    Pill = 6,
    CoffeeTeaToGo = 9,
    CoffeeTeaOpenCup = 10,
    SodaCan = 11,
    WaterBottle = 12,
    SmallBottle = 13,
    Cocktail = 14,
    LargeBottle = 15,
    SodaCanChug = 16,
    ThinPackagedFood = 17,
    ThinPackagedDrink = 18,
    LargeFood = 19,
    CatFood = 20
}

private enum DFConsumableAnimPropSubType {
    Invalid = 0,
    Smoking = 1,
    MrWhitey = 2,
    Addiquit = 3,
    EmergencyCardioregulator = 4,
    Glitter = 5,
    BlackLace = 6,
    HealthBooster = 7,
    Pill_A = 8,
    Pill_B = 9,
    CoffeeTeaToGo = 10,
    CoffeeTeaOpenCup = 11,
    Nicola = 12,
    CirrusCola = 13,
    Tiancha = 14,
    SpunkyMonkey = 15,
    Chromanticore = 16,
    WaterBottle = 17,
    BrosephBottle = 18,
    AbydosSmall = 19,
    Cocktail = 20,
    Vatnajokull = 21,
    Wine = 22,
    CalaveraFeliz = 23,
    Champaradise = 24,
    Donaghys = 25,
    Centzon = 26,
    JoeTiel = 27,
    AbydosLarge = 28,
    Bumelant = 29,
    ChamparadiseInverted = 30,
    JoeTielInverted = 31,
    CentzonInverted = 32,
    Odickin = 33,
    OdickinInverted = 34,
    Bolshevik = 35,
    TequilaEspecial = 36,
    CentzonIndigoUnique = 37,
    TequilaEspecialInverted = 38,
    PingoPalido = 39,
    GenericHooch = 40,
    TwentyFirstStout = 41,
    BlueGrass = 42,
    ChromanticoreChug = 43,
    SainRuisseau = 44,
    Burrito = 45,
    Holobites = 46,
    Moonchies = 47,
    LeelouBeans = 48,
    PopTurd = 49,
    ShwabShwab = 50,
    ThinPackagedGeneric = 51,
    CatFood = 52,
    DaringDairy = 53,
    ThinPackagedGenericLarge = 54,
    SynthSnack = 55,
    SynthSnackNoLabel = 56,
    CandyBar = 57,
    LeelouBeansInverted = 58,
    RAMNugs = 59,
    Wontons = 60,
    Taco = 61,
    HotDog = 62,
    SoupLight = 63,
    SoupDark = 64,
    LargePackagedGenericGold = 65,
    LargePackagedGenericSilver = 66,
    Fruit = 67,
    BeefCan = 68,
    Ramen = 69,
    Pizza = 70,
    MeatLog = 71,
    Nigiri = 72,
    DriedMeat = 73,
    Sandwich = 74,
    Pierogi = 75,
    Cupcake = 76,
    Norimaki = 77,
    Jellytricity = 78,
    Immunosuppressant = 79
}

private enum DFConsumableAnimCooldownExceptionType {
    None = 0,
    Unique = 1,
    Drug = 2,
    Alcohol = 3,
    Pharmaceutical = 4
}

private struct DFConsumableAnimCooldownEntry {
    public let subType: DFConsumableAnimSubType;
    public let propType: DFConsumableAnimPropType;
    public let propSubType: DFConsumableAnimPropSubType;
    public let cooldownExceptionType: DFConsumableAnimCooldownExceptionType;
    public let id: Int32;
    public let timestamp: Float;
}

private enum DFDrugsAnimID {
    Invalid = 0,
    Smoking = 1,
    MrWhitey = 2,
    Addiquit = 3,
    EmergencyCardioregulator = 4,
    Glitter = 5,
    BlackLace = 6,
    HealthBooster = 7,
    Pill_A_Blue = 8,
    Pill_A_Green = 9,
    Pill_A_Pink = 10,
    Pill_B_Red = 11,
    Pill_B_Green = 12,
    Pill_B_Pink = 13,
    Immunosuppressant = 14,
    SmokingRepeat = 15,
    SmokingRepeatFlick = 16,
    SmokingRepeatFinish = 17
}

private enum DFDrinkSipRightHandAnimID {
    Invalid = 0,
    CoffeeTeaToGo = 1,
    CoffeeTeaOpenCup = 2,
    Nicola_A = 3,
    Nicola_B = 4,
    CirrusCola_A = 5,
    CirrusCola_B = 6,
    Tiancha = 7,
    SpunkyMonkey = 8,
    Chromanticore = 9,
    WaterBottle = 10,
    BrosephBrown = 11,
    BrosephBlue = 12,
    AbydosSmall = 13,
    BrosephBrownInverted = 14,
    Cocktail = 15,
    Vatnajokull = 16
}

private enum DFDrinkChugLeftHandAnimID {
    Invalid = 0,
    Wine = 1,
    CalaveraFeliz = 2,
    Champaradise = 3,
    Donaghys = 4,
    Centzon = 5,
    JoeTiel = 6,
    AbydosLarge = 7,
    Bumelant = 8,
    ChamparadiseInverted = 9,
    JoeTielInverted = 10,
    CentzonInverted = 11,
    Odickin = 12,
    OdickinInverted = 13,
    Bolshevik = 14,
    TequilaEspecial = 15,
    CentzonIndigoUnique = 16,
    TequilaEspecialInverted = 17,
    PingoPalido = 18,
    GenericHooch = 19,
    TwentyFirstStout = 20,
    BlueGrass = 21,
    ChromanticoreChug = 22,
    SainRuisseau = 23
}

private enum DFEatDrinkThinPackagedLeftHandAnimID {
    Invalid = 0,
    Burrito_A = 1,
    Burrito_B = 2,
    Burrito_C = 3,
    Holobites = 4,
    Moonchies = 5,
    LeelouBeans = 6,
    PopTurd = 7,
    ShwabShwab = 8,
    ThinPackagedGeneric = 9,
    CatFood = 10,
    DaringDairy = 11,
    ThinPackagedGenericLarge = 12,
    SynthSnack = 13,
    SynthSnackNoLabel = 14,
    CandyBar = 15,
    LeelouBeansInverted = 16,
    RAMNugs = 17
}

private enum DFEatLookDownRightHandAnimID {
    Invalid = 0,
    Wontons = 1,
    Taco = 2,
    HotDog = 3,
    SoupLight = 4,
    SoupDark = 5,
    LargePackagedGenericGold = 6,
    LargePackagedGenericSilver = 7,
    Fruit = 8,
    BeefCan = 9,
    Ramen = 10,
    Pizza = 11,
    MeatLog = 12,
    Nigiri = 13,
    DriedMeat = 14,
    PizzaUnique = 15,
    SandwichUnique = 16,
    PierogiUnique = 17,
    CupcakeUnique = 18,
    Norimaki = 19,
    Jellytricity = 20
}

private struct DFConsumableAnimFX {
    let audio: CName = n"";
    let vfx: CName = n"";
    let statusEffect: TweakDBID = t"";
}

public struct DFConsumableAnimDatum {
    let type: DFConsumableAnimType;
    let subType: DFConsumableAnimSubType;
    let propType: DFConsumableAnimPropType;
    let propSubType: DFConsumableAnimPropSubType;
    let cooldownExceptionType: DFConsumableAnimCooldownExceptionType;
    let id: Int32;
    let tag: CName;
    let priority: Int32;
    let fallbackFX: DFConsumableAnimFX;
    let maxPlaybackCount: Int32;
    let fromRelaxAction: Bool;
}

public class ProcessFallbackFXQueueDelayCallback extends DFDelayCallback {
    public static func Create() -> ref<DFDelayCallback> {
        //DFProfile();
        return new ProcessFallbackFXQueueDelayCallback();
    }

    public func InvalidateDelayID() -> Void {
        //DFProfile();
        let animationService: ref<DFAnimationService> = DFAnimationService.Get();
        animationService.processFallbackFXQueueDelayID = GetInvalidDelayID();
    }

    public func Callback() -> Void {
        //DFProfile();
        DFAnimationService.Get().OnProcessFallbackFX();
    }
}
