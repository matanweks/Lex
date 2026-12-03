import Foundation

/// How an exercise is loaded, which decides its weight steps, warm-ups and what a set records.
public enum Kind: String, Codable, Hashable, Sendable {
    case barbell, dumbbell, kettlebell, machine, plate
    /// Reps only.
    case bodyweight
    /// The weight is help (an assisted pull-up machine): less is harder.
    case assisted
    /// Held for time: a set's "reps" are seconds.
    case duration
    /// Distance or time cardio (running, rowing): logged as minutes.
    case cardio

    /// The smallest change in weight the gym allows.
    public var step: Double {
        switch self {
        case .barbell, .machine: 2.5
        case .dumbbell: 2
        case .kettlebell: 4
        case .plate, .assisted: 5
        case .bodyweight, .duration, .cardio: 0
        }
    }

    /// The lightest weight there is (an empty bar is 20 kg).
    public var minimum: Double {
        switch self {
        case .barbell: 20
        case .dumbbell: 2
        case .kettlebell: 4
        case .machine, .plate: 5
        case .assisted, .bodyweight, .duration, .cardio: 0
        }
    }

    public var usesWeight: Bool {
        switch self {
        case .barbell, .dumbbell, .kettlebell, .machine, .plate, .assisted: true
        case .bodyweight, .duration, .cardio: false
        }
    }

    /// "kg", "kg each" or "kg help".
    public var unit: String {
        switch self {
        case .dumbbell, .kettlebell: "kg each"
        case .assisted: "kg help"
        default: "kg"
        }
    }

    /// Rounds to a weight the gym has.
    public func round(_ weight: Double) -> Double {
        guard step > 0 else { return max(0, weight) }
        return max(minimum, (weight / step).rounded() * step)
    }
}

public enum DemoMatch: String, Codable, Hashable, Sendable {
    /// The demo shows this exercise.
    case exact
    /// The demo shows a similar movement (a pec deck with the dumbbell fly demo).
    case close
    /// No demo: it goes on the list to check.
    case none
}

/// One of the person's Hevy exercises, as Spotter understands it.
public struct ExerciseInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String { templateId }
    /// Hevy's exercise template id; empty for a no-weights swap Hevy doesn't have.
    public var templateId: String
    public var title: String
    public var kind: Kind
    public var rig: String?
    public var match: DemoMatch
    /// Chest, Back, Shoulders, Arms, Legs, Core, Cardio or Other.
    public var group: String
    /// Hevy's muscle groups for the exercise ("chest", "upper_back").
    public var primaryMuscle: String?
    public var secondaryMuscles: [String]?
    public var isCustom: Bool
    /// Hevy's own picture of the exercise (a small still), when it has one.
    public var thumbnail: String?

    public init(templateId: String, title: String, kind: Kind, rig: String?, match: DemoMatch, group: String, primaryMuscle: String? = nil,
                secondaryMuscles: [String]? = nil, isCustom: Bool = false, thumbnail: String? = nil) {
        self.templateId = templateId
        self.title = title
        self.kind = kind
        self.rig = rig
        self.match = match
        self.group = group
        self.primaryMuscle = primaryMuscle
        self.secondaryMuscles = secondaryMuscles
        self.isCustom = isCustom
        self.thumbnail = thumbnail
    }

    /// What the demo body lights up and the set screen names.
    public var muscles: Muscles { Muscles.of(self) }

    /// Heavy lower-body lifts take longer per set (4.5 minutes instead of 3).
    public var isHeavyLower: Bool {
        guard kind == .barbell || kind == .machine, let rig else { return false }
        return ["squat", "fsquat", "deadlift", "rdl", "legpress", "lungebar", "hipthrust"].contains(rig)
    }

    public var isLowerBody: Bool { group == "Legs" || ["deadlift", "rdl"].contains(rig ?? "") }
}

public enum Classifier {
    public static func info(_ template: HevyTemplate, catalog: Catalog = .shared) -> ExerciseInfo {
        let kind = kind(template)
        let row = catalog.row(title: template.title)
        let group = row?.group ?? group(muscle: template.primaryMuscleGroup)
        let rig: String?
        let match: DemoMatch
        if let row, let r = row.rig {
            rig = r
            match = row.close ? .close : .exact
        } else if let r = guessRig(title: template.title, kind: kind), catalog.rigs[r] != nil {
            rig = r
            match = .close
        } else {
            rig = nil
            match = .none
        }
        return ExerciseInfo(templateId: template.id, title: template.title, kind: kind, rig: rig, match: match, group: group,
                            primaryMuscle: template.primaryMuscleGroup, secondaryMuscles: template.secondaryMuscleGroups, isCustom: template.isCustom ?? false,
                            thumbnail: template.thumbnailUrl)
    }

    public static func kind(_ template: HevyTemplate) -> Kind {
        let type = template.type
        // The spec lists the custom-exercise types; Hevy's own exercises also use
        // bodyweight_weighted, bodyweight_assisted, floors_duration and steps_duration.
        switch type {
        case "reps_only", "bodyweight_reps", "bodyweight_weighted", "weighted_bodyweight": return .bodyweight
        case "bodyweight_assisted", "bodyweight_assisted_reps": return .assisted
        case "duration", "weight_duration": return .duration
        case "distance_duration", "short_distance_weight", "floors_duration", "steps_duration": return .cardio
        default: break
        }
        if type.contains("distance") { return .cardio }
        if type.contains("duration"), !type.contains("weight") { return .duration }
        let title = template.title.lowercased()
        switch template.equipment {
        case "barbell": return .barbell
        case "dumbbell": return .dumbbell
        case "kettlebell": return .kettlebell
        case "plate": return .plate
        case "none":
            return type.contains("weight") ? (title.contains("kettlebell") ? .kettlebell : .machine) : .bodyweight
        default: return title.contains("kettlebell") ? .kettlebell : .machine
        }
    }

    static func group(muscle: String?) -> String {
        switch muscle {
        case "chest": "Chest"
        case "lats", "upper_back", "lower_back", "traps": "Back"
        case "shoulders": "Shoulders"
        case "biceps", "triceps", "forearms": "Arms"
        case "quadriceps", "hamstrings", "glutes", "calves", "abductors", "adductors": "Legs"
        case "abdominals": "Core"
        case "cardio": "Cardio"
        default: "Other"
        }
    }

    /// A close-match demo from the words in a title Spotter has no row for (custom exercises,
    /// variations). Nil when nothing fits well: that exercise goes on the list to check.
    static func guessRig(title: String, kind: Kind) -> String? {
        let t = title.lowercased().replacingOccurrences(of: "-", with: " ")
        func has(_ words: String...) -> Bool { words.contains { t.contains($0) } }
        let barbell = kind == .barbell, dumbbell = kind == .dumbbell || kind == .kettlebell, body = kind == .bodyweight
        if has("leg press") { return "legpress" }
        if has("hack squat") { return "squat" }
        if has("front squat") { return "fsquat" }
        if has("goblet") { return "goblet" }
        if has("bulgarian", "rear foot elevated") { return "bss" }
        if has("jumping lunge", "jump lunge", "split jump") { return "jumplunge" }
        if has("reverse lunge") { return "revlunge" }
        if has("jump squat", "squat jump") { return "jumpsquat" }
        if has("split squat", "lunge", "step up") { return body ? "bwlunge" : barbell ? "lungebar" : "lunge" }
        if has("squat") { return body ? "bwsquat" : dumbbell ? "goblet" : "squat" }
        if has("back extension", "hyperextension", "reverse hyper") { return "backext" }
        if has("romanian", "rdl", "stiff leg", "good morning") { return "rdl" }
        if has("deadlift", "rack pull") { return "deadlift" }
        if has("hip thrust") { return "hipthrust" }
        if has("single leg") && has("bridge") { return "slbridge" }
        if has("glute bridge", "bridge") { return "bridge" }
        if has("swing") { return "kbswing" }
        if has("leg extension") { return "legext" }
        if has("nordic") { return "nordic" }
        if has("lying leg curl", "prone leg curl") { return "lylegcurl" }
        if has("leg curl", "hamstring curl", "hamstrings curl") { return "legcurl" }
        if has("abduct") { return "abduct" }
        if has("adduct") { return "adduct" }
        if has("seated calf") { return "seatcalf" }
        if has("calf") { return body ? "bwcalf" : "calf" }
        if has("clap") && has("push") { return "clappush" }
        if has("push up", "pushup", "press up") { return has("pike") ? "pike" : has("diamond", "close grip") ? "diapush" : "pushup" }
        if has("incline") && has("press", "bench") { return barbell ? "incline" : "incdb" }
        if has("bench press", "chest press", "floor press") { return barbell ? "bench" : "dbbench" }
        if has("rear delt", "reverse fly", "reverse flye") { return "reardelt" }
        if has("crossover", "cable fly", "cable flye") { return "cablefly" }
        if has("fly", "flye", "pec deck") { return "fly" }
        if has("bench dip") { return "benchdip" }
        if has("dip") { return "dip" }
        if has("pulldown", "pull down") { return "pulldown" }
        if has("chin up", "chinup") { return "chinup" }
        if has("negative") && has("pull") { return "negpull" }
        if has("pull up", "pullup") { return "pullup" }
        if has("inverted row") { return "invrow" }
        if has("upright row") { return "uprow" }
        if has("row") { return has("chest supported", "incline") ? "csrow" : has("cable", "seated") ? "crow" : dumbbell ? "dbrow" : "row" }
        if has("face pull") { return "face" }
        if has("shrug") { return dumbbell ? "dbshrug" : "shrug" }
        if has("lateral raise", "side raise", "y raise") { return "lateral" }
        if has("front raise") { return "front" }
        if has("overhead press", "shoulder press", "military press", "arnold", "push press") { return barbell ? "press" : dumbbell && !has("seated") ? "dbpress" : "ohp" }
        if has("pushdown", "push down") { return has("rope") ? "ropepush" : "pushdown" }
        if has("skull", "lying triceps extension", "lying tricep extension") { return "skull" }
        if has("triceps extension", "tricep extension", "overhead extension", "kickback") { return "ohext" }
        if has("hammer") { return "hammer" }
        if has("wrist curl") { return "wristcurl" }
        if has("preacher", "scott curl") { return "preacher" }
        if has("curl") { return has("cable") ? "ccurl" : has("ez bar", "ez curl") ? "ezcurl" : barbell ? "bcurl" : "curl" }
        if has("burpee") { return "burpee" }
        if has("dead bug") { return "deadbug" }
        if has("woodchop", "wood chop", "cable twist") { return "woodchop" }
        if has("twist") { return "russtwist" }
        if has("bicycle") { return "bicycle" }
        if has("cable crunch", "kneeling crunch") { return "cablecrunch" }
        if has("crunch", "sit up", "situp") { return "crunch" }
        if has("leg raise", "knee raise", "toes to bar") { return "legraise" }
        if has("side plank") { return "sideplank" }
        if has("plank", "ab wheel", "hollow") { return "plank" }
        if has("superman") { return "superman" }
        if has("cycling", "bike", "spin") { return "bike" }
        if has("treadmill") { return "treadmill" }
        return nil
    }
}
