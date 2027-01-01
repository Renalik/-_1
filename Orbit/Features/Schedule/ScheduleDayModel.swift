import SwiftUI

/// Задача в календаре (§5.1): всё, что нужно блоку на шкале и строке «весь день».
struct ScheduleBlockModel: Identifiable, Hashable {
    let id: UUID
    let title: String
    /// Время «09:00–10:30» по настройке 12/24 ч; у задач без времени пусто.
    let timeText: String
    /// Отрезок внутри дня; `nil` у задач без времени.
    let span: TimelineSpan?
    let color: HexColor
    let iconName: String?
    /// Экземпляр «Моей недели» — маленький значок повтора.
    let isRepeating: Bool
    let status: TaskStatus
    /// 5…95, только для `partial` (для VoiceOver).
    var partialPercent: Int? = nil
    /// Можно перенести и растянуть на шкале (3.2): задача целиком внутри дня.
    var isMovable = true

    var isCancelled: Bool { status == .cancelled }
    var isDone: Bool { status == .done }
}

/// Задачи выбранного дня, разложенные для календаря: «весь день» списком над шкалой, остальные на шкале.
struct ScheduleDay {
    let allDay: [ScheduleBlockModel]
    let timed: [ScheduleBlockModel]

    /// Начало первой неотменённой задачи со временем — цель автоскролла для не-сегодняшнего дня.
    var firstStartMinute: Int? {
        timed.filter { !$0.isCancelled }.compactMap { $0.span?.startMinute }.min()
    }

    static func make(tasks: [TaskItem], day: Date, categories: [UUID: TaskCategory], fallback: HexColor,
                     use24Hour: Bool, calendar: OrbitCalendar = .current) -> ScheduleDay {
        var allDay: [ScheduleBlockModel] = []
        var timed: [ScheduleBlockModel] = []
        for task in tasks {
            let category = task.categoryID.flatMap { categories[$0] }
            let span = task.isAllDay ? nil : TimelineSpan.make(start: task.start, end: task.end, day: day, calendar: calendar)
            let model = ScheduleBlockModel(
                id: task.id,
                title: task.title,
                timeText: task.isAllDay ? ""
                    : TaskTimeText.range(start: task.start, end: task.end, use24Hour: use24Hour, calendar: calendar),
                span: span,
                color: category.flatMap { HexColor(hex: $0.colorHex) } ?? fallback,
                iconName: category?.iconName,
                isRepeating: task.source == .template,
                status: task.status,
                partialPercent: task.partialPercent,
                isMovable: !task.isAllDay && TimelineSpan.isInside(start: task.start, end: task.end, day: day,
                                                                   calendar: calendar))
            if task.isAllDay {
                allDay.append(model)
            } else if span != nil {
                timed.append(model)
            }
        }
        return ScheduleDay(allDay: allDay, timed: timed)
    }

    /// «Моя неделя» (3.3): задачи шаблона на день недели, разложенные на опорный день.
    /// Выключенные шаблоны показываются приглушёнными (как отменённые).
    static func make(templates: [TemplateSpec], day: Date, categories: [UUID: TaskCategory], fallback: HexColor,
                     use24Hour: Bool, calendar: OrbitCalendar = .current) -> ScheduleDay {
        var allDay: [ScheduleBlockModel] = []
        var timed: [ScheduleBlockModel] = []
        let dayStart = calendar.startOfDay(day)
        for template in templates {
            let category = template.categoryID.flatMap { categories[$0] }
            let isAllDay = template.startMinute == nil || template.endMinute == nil
            let start = calendar.date(on: dayStart, minute: template.startMinute ?? 0)
            let end = calendar.date(on: dayStart, minute: template.endMinute ?? 0)
            let model = ScheduleBlockModel(
                id: template.id,
                title: template.title,
                timeText: isAllDay ? "" : TaskTimeText.range(start: start, end: end, use24Hour: use24Hour, calendar: calendar),
                span: isAllDay ? nil : TimelineSpan.make(start: start, end: end, day: dayStart, calendar: calendar),
                color: category.flatMap { HexColor(hex: $0.colorHex) } ?? fallback,
                iconName: category?.iconName,
                isRepeating: false,
                status: template.isActive ? .pending : .cancelled,
                isMovable: !isAllDay)
            if isAllDay { allDay.append(model) } else if model.span != nil { timed.append(model) }
        }
        return ScheduleDay(allDay: allDay, timed: timed)
    }
}
