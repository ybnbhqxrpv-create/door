import SwiftUI
import CoreBluetooth

struct ContentView: View {
    @EnvironmentObject var ble: BLEManager
    @State private var selected = 0
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.035,green:0.055,blue:0.09),Color(red:0.12,green:0.07,blue:0.19)],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
            VStack(spacing:16) {
                HStack {
                    VStack(alignment:.leading,spacing:4) {
                        Text("LeZn D14").font(.largeTitle.bold())
                        Text("CAT LAB · iOS 0.9.6").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(ble.connected ? "ПОДКЛЮЧЁН" : "НЕ ПОДКЛЮЧЁН")
                        .font(.caption.bold()).padding(9)
                        .background(ble.connected ? Color.green.opacity(0.18):Color.orange.opacity(0.15),in:Capsule())
                }
                HStack(spacing:12) {
                    stat("BLE",ble.connected ? "ONLINE":"OFFLINE",.cyan)
                    stat("FFF2",ble.notificationsOn ? "ПОДПИСКА":"ОЖИДАНИЕ",.purple)
                    stat("УСТРОЙСТВ",String(ble.devices.count),.pink)
                }
                HStack(spacing:10) {
                    Button { ble.startScan() } label: { Label("Поиск замка",systemImage:"dot.radiowaves.left.and.right").frame(maxWidth:.infinity) }
                        .buttonStyle(MainButton(color:.purple))
                    Button { ble.disconnect() } label: { Label("Отключить",systemImage:"xmark.circle").frame(maxWidth:.infinity) }
                        .buttonStyle(MainButton(color:.gray))
                }
                Picker("Раздел",selection:$selected) {
                    Text("Замок").tag(0); Text("Диагностика").tag(1); Text("Журнал").tag(2)
                }.pickerStyle(.segmented)
                if selected == 0 {
                    VStack(alignment:.leading,spacing:12) {
                        Text("Найденные устройства").font(.headline)
                        if ble.devices.isEmpty { Text("Нажми «Поиск замка». Ищем HSJ-LOCK / LeZn D14.").foregroundStyle(.secondary).padding(.vertical,24) }
                        ForEach(ble.devices) { d in
                            Button { ble.connect(d) } label: {
                                HStack {
                                    VStack(alignment:.leading) { Text(d.name).font(.headline); Text(d.id).font(.caption.monospaced()).foregroundStyle(.secondary) }
                                    Spacer(); Text("\(d.rssi) dBm").foregroundStyle(.cyan)
                                    Image(systemName:"chevron.right")
                                }.padding(13).background(Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:14))
                            }.buttonStyle(.plain)
                        }
                        Divider()
                        Text(ble.status).font(.subheadline).foregroundStyle(.cyan)
                        HStack {
                            Button("Прочитать FFF3") { ble.readFFF3() }.buttonStyle(MainButton(color:.teal)).disabled(!ble.connected)
                            Button("Запрос Session ID") { ble.requestSessionID() }.buttonStyle(MainButton(color:.pink)).disabled(!ble.connected || !ble.notificationsOn)
                        }
                        Text("Запрос Session ID — служебный диагностический пакет, не команда открытия двери.").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                } else if selected == 1 {
                    ScrollView {
                        VStack(alignment:.leading,spacing:10) {
                            Text("GATT / BLE").font(.headline)
                            Text(ble.gattReport.isEmpty ? "Список сервисов появится после подключения." : ble.gattReport).font(.system(.caption,design:.monospaced))
                            Divider(); Text("FFF3").font(.headline)
                            Text(ble.fff3Value.isEmpty ? "Нет данных" : ble.fff3Value).font(.system(.caption,design:.monospaced))
                            Divider(); Text("BLE-реклама").font(.headline)
                            Text(ble.advertisement).font(.system(.caption,design:.monospaced))
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(16)
                    }.background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                } else {
                    VStack(alignment:.leading) {
                        HStack { Text("События").font(.headline); Spacer(); Button("Очистить") { ble.clearLog() }.font(.caption) }
                        ScrollView { LazyVStack(alignment:.leading,spacing:7) {
                            ForEach(Array(ble.logs.enumerated()),id:\.offset) { item in Text(item.element).font(.system(.caption2,design:.monospaced)).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled) }
                        }}
                    }.padding(14).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                }
                HStack { Text("🐈 Пиксель").font(.headline); Spacer(); Text("Лаборатория протокола").font(.caption).foregroundStyle(.secondary) }
            }.padding()
        }
    }
    func stat(_ title:String,_ value:String,_ color:Color)->some View {
        VStack(alignment:.leading,spacing:5) { Text(title).font(.caption).foregroundStyle(.secondary); Text(value).font(.caption.bold()).foregroundStyle(color).lineLimit(1) }
            .frame(maxWidth:.infinity,alignment:.leading).padding(12).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:14))
    }
}
struct MainButton: ButtonStyle {
    var color:Color
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.caption.bold()).padding(12).background(color.opacity(configuration.isPressed ? 0.25:0.17),in:RoundedRectangle(cornerRadius:13)).overlay(RoundedRectangle(cornerRadius:13).stroke(color.opacity(0.5)))
    }
}
