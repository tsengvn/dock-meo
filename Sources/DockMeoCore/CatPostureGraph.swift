import CoreGraphics
import Foundation

public enum CatGoal: Equatable, Sendable {
    case sit
    case sitLook(faceX: CGFloat?)
    case groom
    case sleep(SleepPose)
    case walk
    case run
    case jump(to: Perch, customTargetX: CGFloat?)
    case petted
}

public enum CatTransitionStep: Equatable, Sendable {
    case wakeStretchToSit
    case wakeStartleUp
    case sit
    case sitLook(faceX: CGFloat?)
    case sitToGroom
    case groom
    case groomToSit
    case sitToLieDown(SleepPose)
    case sleepRoll(SleepPose)
    case sleep(SleepPose)
    case walk
    case run
    case jump(to: Perch, customTargetX: CGFloat?)
    case petted
}

public enum CatPostureGraph {
    public static func posture(for state: CatActivityState) -> CatPosture {
        switch state {
        case .sleep(let pose):
            return .asleep(pose)
        case .sleepTap1EarTwitch, .sleepTap2PawOverNose, .sleepRoll:
            return .asleep(.curled)
        case .sit, .sitLook, .sitToGroom, .groom, .groomToSit, .petted, .wakeStretchToSit, .sitToLieDown:
            return .sitting
        case .walk, .run, .wakeStartleUp, .startled:
            return .standing
        case .jump:
            return .airborne
        case .tuckedOffscreen:
            return .asleep(.curled)
        }
    }

    public static func isAsleep(_ state: CatActivityState) -> Bool {
        switch state {
        case .sleep, .sleepTap1EarTwitch, .sleepTap2PawOverNose, .sleepRoll:
            return true
        default:
            return false
        }
    }

    /// Structurally forbids illegal direct posture hops.
    public static func isDirectEdgeAllowed(from: CatActivityState, to: CatActivityState) -> Bool {
        if from == to { return true }

        let fromAsleep = isAsleep(from)
        if fromAsleep {
            switch to {
            case .walk, .run, .jump, .groom, .sitToGroom, .sit, .sitLook, .petted:
                return false
            case .wakeStretchToSit, .wakeStartleUp, .sleepTap1EarTwitch, .sleepTap2PawOverNose, .sleepRoll, .sleep, .tuckedOffscreen:
                return true
            default:
                return false
            }
        }

        if case .jump(let phase) = from {
            switch to {
            case .sleep, .sleepTap1EarTwitch, .sleepTap2PawOverNose, .sleepRoll:
                return false
            case .jump:
                return phase != .land
            case .sit, .sitLook, .walk, .run, .petted, .tuckedOffscreen:
                return phase == .land
            default:
                return phase == .land && to == .sit
            }
        }

        if from == .walk || from == .run {
            switch to {
            case .sleep, .sleepTap1EarTwitch, .sleepTap2PawOverNose, .sleepRoll:
                return false
            case .groom, .sitToGroom:
                return false
            default:
                return true
            }
        }

        if from == .groom || from == .sitToGroom {
            switch to {
            case .sleep, .sleepTap1EarTwitch, .sleepTap2PawOverNose, .jump, .walk, .run:
                return false
            default:
                return true
            }
        }

        if from == .sit || from == .sitLook {
            switch to {
            case .sleep, .sleepTap1EarTwitch, .sleepTap2PawOverNose:
                return false
            case .groom:
                return false
            default:
                return true
            }
        }

        return true
    }

    /// Plans the legal ordered transition chain from `current` state to `goal`.
    public static func planTransition(
        from current: CatActivityState,
        toGoal goal: CatGoal,
        isEmergency: Bool = false
    ) -> [CatTransitionStep] {
        var steps: [CatTransitionStep] = []

        switch goal {
        case .sleep(let targetPose):
            if case .sleep(let currentPose) = current {
                if currentPose != targetPose {
                    steps.append(.sleepRoll(targetPose))
                    steps.append(.sleep(targetPose))
                } else {
                    steps.append(.sleep(targetPose))
                }
            } else if isAsleep(current) {
                steps.append(.sleepRoll(targetPose))
                steps.append(.sleep(targetPose))
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
                steps.append(.sitToLieDown(targetPose))
                steps.append(.sleep(targetPose))
            } else if current == .walk || current == .run || current == .wakeStartleUp || current == .startled {
                steps.append(.sit)
                steps.append(.sitToLieDown(targetPose))
                steps.append(.sleep(targetPose))
            } else if case .jump = current {
                steps.append(.sit)
                steps.append(.sitToLieDown(targetPose))
                steps.append(.sleep(targetPose))
            } else {
                steps.append(.sitToLieDown(targetPose))
                steps.append(.sleep(targetPose))
            }

        case .sit:
            if isAsleep(current) {
                steps.append(isEmergency ? .wakeStartleUp : .wakeStretchToSit)
                steps.append(.sit)
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
                steps.append(.sit)
            } else {
                steps.append(.sit)
            }

        case .sitLook(let faceX):
            if isAsleep(current) {
                steps.append(isEmergency ? .wakeStartleUp : .wakeStretchToSit)
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
            }
            steps.append(.sitLook(faceX: faceX))

        case .groom:
            if isAsleep(current) {
                steps.append(.wakeStretchToSit)
                steps.append(.sitToGroom)
                steps.append(.groom)
            } else if current == .groom {
                steps.append(.groom)
            } else if current == .sitToGroom {
                steps.append(.groom)
            } else {
                if current == .walk || current == .run {
                    steps.append(.sit)
                }
                steps.append(.sitToGroom)
                steps.append(.groom)
            }

        case .walk:
            if isAsleep(current) {
                steps.append(isEmergency ? .wakeStartleUp : .wakeStretchToSit)
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
            }
            steps.append(.walk)

        case .run:
            if isAsleep(current) {
                steps.append(isEmergency ? .wakeStartleUp : .wakeStretchToSit)
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
            }
            steps.append(.run)

        case .jump(let target, let customTargetX):
            if isAsleep(current) {
                if isEmergency {
                    steps.append(.wakeStartleUp)
                } else {
                    steps.append(.wakeStretchToSit)
                    steps.append(.sitLook(faceX: customTargetX ?? target.centerX))
                }
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
                steps.append(.sitLook(faceX: customTargetX ?? target.centerX))
            } else if current != .sitLook && current != .wakeStartleUp && !isEmergency {
                steps.append(.sitLook(faceX: customTargetX ?? target.centerX))
            }
            steps.append(.jump(to: target, customTargetX: customTargetX))

        case .petted:
            if isAsleep(current) {
                steps.append(.wakeStretchToSit)
            } else if current == .groom || current == .sitToGroom {
                steps.append(.groomToSit)
            }
            steps.append(.petted)
        }

        return steps
    }
}
