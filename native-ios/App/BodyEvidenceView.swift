import SwiftUI

struct BodyEvidenceView: View {
    let object: Catalog.Body
    let usesPublishedPeriod: Bool
    @Environment(\.locale) private var locale
    private var catalog: BodyEvidence? { BodyEvidence.bundled }
    private var format: BodyEvidencePresentation { BodyEvidencePresentation(locale:locale) }

    var body: some View {
        if let record=catalog?.bodies[object.id] {
            let missing=Set(unknownLabels(record))
            warnings(record)
            ForEach(BodyEvidenceGroup.order(category:object.category,isPulsar:object.pulsarPeriod != nil),id:\.self) { group in
                groupSection(group,record:record,missing:missing)
            }
            Section {
                NavigationLink {
                    sourceList(record)
                } label: {
                    Label("card.sources",systemImage:"books.vertical")
                }
            } footer: {
                if let date=catalog?.checked {
                    Text("Сверено: \(date)")
                }
            }
        } else {
            Section("Данные из источников") {
                Text("Снимок данных недоступен").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func warnings(_ record:BodyEvidence.Record) -> some View {
        if let description=status(record.status) {
            Section("card.dataStatus") {
                Text(description).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func groupSection(_ group:BodyEvidenceGroup,record:BodyEvidence.Record,
                                          missing:Set<BodyDatum>)->some View {
        let keys=BodyDatum.allCases.filter { $0.presentationGroup==group && (record[$0] != nil || missing.contains($0)) }
        let spectral=group == .physical ? record.spectralType:nil
        let horizons=group == .mission ? record.trajectory:nil
        if !keys.isEmpty || spectral != nil || horizons != nil {
            Section(LocalizedStringKey("card.group."+group.rawValue)) {
                if let spectral { LabeledContent("Спектральный класс",value:spectral) }
                if let horizons { LabeledContent("Решение Horizons",value:horizons) }
                ForEach(keys,id:\.self) { key in
                    if let fact=record[key] {
                        NavigationLink {
                            factDetails(key,fact)
                        } label: {
                            VStack(alignment:.leading,spacing:4) {
                                metricRow(title(key),value:format.decorated(typedNumber(key,fact.value),kind:fact.kind))
                                if let source=catalog?.sources[fact.source] {
                                    Text(verbatim:source.title).font(.caption).foregroundStyle(.secondary)
                                }
                            }.accessibilityElement(children:.combine)
                        }
                    } else {
                        LabeledContent(title(key)) {
                            Text("Нет проверенного значения").foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func metricRow(_ title:LocalizedStringKey,value:String)->some View {
        ViewThatFits(in:.horizontal) {
            HStack(alignment:.firstTextBaseline) {
                Text(title).fixedSize(horizontal:true,vertical:false)
                Spacer(minLength:12)
                Text(verbatim:value).monospacedDigit().fixedSize(horizontal:true,vertical:false)
            }
            VStack(alignment:.leading,spacing:4) {
                Text(title)
                Text(verbatim:value).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children:.combine)
    }

    private func factDetails(_ key:BodyDatum,_ fact:BodyEvidence.Value)->some View {
        List {
            Section("card.value") {
                Text(verbatim:format.decorated(typedNumber(key,fact.value),kind:fact.kind))
                    .font(.title3.weight(.semibold)).monospacedDigit()
                    .textSelection(.enabled)
                Text(fact.kind.label).foregroundStyle(.secondary)
                if let uncertainty=format.uncertainty(plus:fact.plus,minus:fact.minus,scale:displayScale(key,fact.value)) {
                    LabeledContent("card.uncertainty") {
                        let unit=displayUnit(key,fact.value)
                        Text(verbatim:unit.isEmpty ? uncertainty:uncertainty+" "+unit).monospacedDigit()
                    }
                }
            }
            if let source=catalog?.sources[fact.source] {
                Section("card.source") {
                    Link(destination:fact.reference ?? source.url) {
                        Label { Text(verbatim:source.title) } icon: { Image(systemName:"arrow.up.right") }
                    }
                    if let detail=fact.detail {
                        Text(verbatim:detail).font(.footnote).foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .navigationTitle(Text(title(key))).navigationBarTitleDisplayMode(.inline)
    }

    private func sourceList(_ record:BodyEvidence.Record)->some View {
        let codes=Set(record.links ?? []).union(record.fields.values.map(\.source)).sorted()
        return List {
            if let name=record.externalName {
                Section { LabeledContent("Имя в источнике",value:name) }
            }
            if record.orbitDiscrepancy == true,!usesPublishedPeriod {
                Section {
                    Text("Период из источника отличается от исходного, но не используется для начальной орбиты.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("card.sources") {
                if codes.isEmpty { Text("card.noSources").foregroundStyle(.secondary) }
                ForEach(codes,id:\.self) { code in
                    if let source=catalog?.sources[code] {
                        Link(destination:source.url) {
                            Label { Text(verbatim:source.title) } icon: { Image(systemName:"arrow.up.right") }
                        }
                    }
                }
            }
        }
        .navigationTitle("card.sources").navigationBarTitleDisplayMode(.inline)
    }

    private func displayScale(_ key:BodyDatum,_ value:Double)->Double {
        key == .rotationDays && abs(value)<1 ? 24:1
    }

    private func displayUnit(_ key:BodyDatum,_ value:Double)->String {
        let unit=displayScale(key,value)==24 ? "h":key.unit
        guard format.isRussian else{return unit}
        switch unit {
        case "d":return "сут."
        case "h":return "ч"
        case "s":return "с"
        case "s/s":return "с/с"
        case "pc":return "пк"
        case "eV":return "эВ"
        case "G":return "Гс"
        case "AU":return "а.е."
        case "km":return "км"
        case "kg":return "кг"
        default:return unit
        }
    }

    private func typedNumber(_ key:BodyDatum,_ value:Double)->String {
        let unit=displayUnit(key,value)
        if key == .startJD || key == .endJD {
            return value.formatted(.number.grouping(.never).precision(.fractionLength(1)).locale(locale))+" "+unit
        }
        let number=format.compact(value*displayScale(key,value))
        if BodyDatum.thermalFields.contains(key),object.category != "star",object.id != "sun" {
            return number+" K ("+format.compact((value-273.15).rounded())+" °C)"
        }
        return unit.isEmpty ? number:number+" "+unit
    }

    private func title(_ datum: BodyDatum) -> LocalizedStringKey {
        if datum == .temperatureK, object.category == "exo" { return "Равновесная температура" }
        if datum == .temperatureK, object.category == "star" || object.id == "sun" { return "Эффективная температура" }
        return datum.title
    }

    private func status(_ status: BodyEvidence.Status?) -> LocalizedStringKey? {
        switch status {
        case .notInArchive:
            return "В выбранной таблице NASA совпадение не найдено. Это не доказательство отсутствия объекта."
        case .refuted:
            return "Публикации оспорили планетную природу сигнала. Объект оставлен в модели, но не считается подтверждённой планетой."
        case .candidate:
            return "catalog.candidate.disclosure"
        case .controversial:
            return "Архив NASA помечает сигнал как спорный. Данные не используются как подтверждённые параметры отрисовки."
        case .spacecraftModel:
            return "Для этого объекта нет отдельной траектории Horizons в комплекте. Положение показано по модели."
        case .horizonsTrack:
            return "Интервал встроенной траектории JPL Horizons. Это не живая телеметрия."
        case .spiceTrack:
            return "mission.spice.disclosure"
        case .meteorStream:
            return "Это поток частиц, а не одиночное тело. Радиус и масса для одной сферы не применимы."
        case .catalogModelOnly:
            return "Новых значений в проверенных источниках не найдено. Ниже показаны параметры модели."
        default: return nil
        }
    }

    private func unknownLabels(_ r: BodyEvidence.Record) -> [BodyDatum] {
        if object.pulsarPeriod != nil { return r[.massSolar] == nil ? [.massSolar] : [] }
        if object.category == "exo" { return r[.rotationDays] == nil ? [.rotationDays] : [] }
        guard ["planet", "moon", "dwarf", "comet"].contains(object.category) else { return [] }
        var missing: [BodyDatum] = []
        if !BodyDatum.thermalFields.contains(where: { r[$0] != nil }) { missing.append(.temperatureK) }
        if ["moon", "dwarf", "comet"].contains(object.category) {
            if r[.gmKm3S2] == nil && r[.massKg] == nil { missing.append(.massKg) }
            if r[.rotationDays] == nil { missing.append(.rotationDays) }
        }
        return missing
    }
}

private extension BodyEvidence.Kind {
    var label: LocalizedStringKey {
        switch self {
        case .measured: return "Наблюдения / измерения"
        case .estimate: return "Оценка / расчёт"
        case .lowerLimit: return "Нижняя граница"
        case .upperLimit: return "Верхняя граница"
        }
    }
}

private extension BodyDatum {
    var title: LocalizedStringKey {
        switch self {
        case .orbitalDays: return "Период обращения"
        case .orbitAU: return "Большая полуось"
        case .orbitalEccentricity: return "Эксцентриситет орбиты"
        case .orbitalInclinationDeg: return "Наклонение орбиты"
        case .obliquityDeg: return "Наклон оси к орбите"
        case .rotationDays: return "Период вращения"
        case .lightCurvePeriodDays: return "Период изменений блеска"
        case .pulseSeconds: return "Период импульсов"
        case .periodDerivative: return "Изменение периода импульсов"
        case .xrayThermalEV: return "Температура рентгеновского спектра (kT∞)"
        case .dipoleGauss: return "Оценка магнитного поля"
        case .radiusKm, .radiusEarth, .radiusSolar: return "Радиус"
        case .gmKm3S2: return "Гравитационный параметр GM"
        case .massKg, .massEarth, .massSolar: return "Масса"
        case .density: return "Средняя плотность"
        case .effectiveGravityMs2: return "Ускорение свободного падения"
        case .escapeSpeedKmS: return "Вторая космическая скорость"
        case .geometricAlbedo: return "Геометрическое альбедо"
        case .temperatureK: return "Температура"
        case .temperatureOneBarK: return "Температура при 1 бар"
        case .temperatureTenthBarK: return "Температура при 0,1 бар"
        case .temperatureLowK: return "Нижняя температура в источнике"
        case .temperatureHighK: return "Верхняя температура в источнике"
        case .distancePC: return "Расстояние от Солнца"
        case .raDeg: return "Прямое восхождение"
        case .decDeg: return "Склонение"
        case .parallaxMas: return "Параллакс"
        case .startJD: return "Начало ряда Horizons"
        case .endJD: return "Конец ряда Horizons"
        }
    }

    var unit: String {
        switch self {
        case .orbitalDays, .rotationDays, .lightCurvePeriodDays: return "d"
        case .orbitalEccentricity, .geometricAlbedo: return ""
        case .orbitalInclinationDeg, .obliquityDeg: return "°"
        case .orbitAU: return "AU"
        case .pulseSeconds: return "s"
        case .periodDerivative: return "s/s"
        case .xrayThermalEV: return "eV"
        case .dipoleGauss: return "G"
        case .radiusKm: return "km"
        case .radiusEarth: return "R⊕"
        case .radiusSolar: return "R☉"
        case .gmKm3S2: return "km³/s²"
        case .massKg: return "kg"
        case .massEarth: return "M⊕"
        case .massSolar: return "M☉"
        case .density: return "g/cm³"
        case .effectiveGravityMs2: return "m/s²"
        case .escapeSpeedKmS: return "km/s"
        case .temperatureK, .temperatureOneBarK, .temperatureTenthBarK, .temperatureLowK, .temperatureHighK: return "K"
        case .distancePC: return "pc"
        case .raDeg, .decDeg: return "°"
        case .parallaxMas: return "mas"
        case .startJD, .endJD: return "JD TDB"
        }
    }
}
