//
//  MaimaiSilentPreview.swift
//  chafenqi
//
//  跳过音频时的过渡做法：估算谱面时长，并用脚本把 `window.Audio` 换成静音替身。
//  播放器阶段 1（SilentClock）完成后删除。
//

import Foundation

enum MaimaiSimaiDuration {
    static let fallback: Double = 180
    private static let tail: Double = 3

    /// 估算 `&inote_<levelIndex+2>` 的时长（秒）：最后一个逗号的时刻 + 3 秒。
    static func estimate(maidata: String, levelIndex: Int) -> Double {
        let text = maidata.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = text.components(separatedBy: "\n")

        var first = 0.0
        for line in lines where line.hasPrefix("&first=") {
            first = Double(line.dropFirst(7).trimmingCharacters(in: .whitespaces)) ?? 0
        }

        // 正文：`&inote_N=` 之后到下一个行首 `&` 之前。
        let marker = "&inote_\(levelIndex + 2)="
        var body = ""
        var inside = false
        for line in lines {
            if inside {
                if line.hasPrefix("&") { break }
                body += line + "\n"
            } else if line.hasPrefix(marker) {
                inside = true
                body += String(line.dropFirst(marker.count)) + "\n"
            }
        }
        guard inside else { return fallback }

        // 去掉 `||` 注释。
        body = body.components(separatedBy: "\n").map { line -> String in
            if let r = line.range(of: "||") { return String(line[..<r.lowerBound]) }
            return line
        }.joined(separator: "\n")

        var t = first
        var bpm: Double?
        var division: Double = 4
        var fixed: Double?
        let chars = Array(body)
        var i = 0
        func read(until close: Character) -> String? {
            var j = i + 1
            var s = ""
            while j < chars.count, chars[j] != close { s.append(chars[j]); j += 1 }
            guard j < chars.count else { return nil }
            i = j
            return s
        }
        scan: while i < chars.count {
            switch chars[i] {
            case "[":
                guard read(until: "]") != nil else { break scan }
            case "(":
                guard let s = read(until: ")") else { break scan }
                if let v = Double(s.trimmingCharacters(in: .whitespaces)), v > 0 { bpm = v }
            case "{":
                guard let s = read(until: "}") else { break scan }
                let v = s.trimmingCharacters(in: .whitespaces)
                if v.hasPrefix("#") {
                    if let f = Double(v.dropFirst()), f >= 0 { fixed = f }
                } else if let d = Double(v), d > 0 {
                    division = d
                    fixed = nil
                }
            case ",":
                if let fixed { t += fixed }
                else {
                    guard let bpm else { return fallback }
                    t += 240 / (bpm * division)
                }
            case "E":
                break scan
            default:
                break
            }
            i += 1
        }
        let result = t + tail
        return result.isFinite && result > tail ? result : fallback
    }
}

extension MaimaiChartPreviewInjection {
    /// 把 `window.Audio` 换成不出声、只计时的假元素，只实现播放器 `HtmlAudioPort` 用到的部分。
    static func silentAudioScript(duration: Double) -> String {
        let d = duration.isFinite && duration > 0 ? duration : MaimaiSimaiDuration.fallback
        return """
        (function(){
          var DURATION = \(d);
          function later(f){ setTimeout(f, 0); }
          class SilentAudio extends EventTarget {
            constructor(src){
              super();
              this.preload = '';
              this._src = '';
              this._pos = 0;
              this._playing = false;
              this._start = 0;
              this._timer = null;
              if (src) this.src = src;
            }
            get src(){ return this._src; }
            set src(v){
              this._src = String(v);
              var self = this;
              later(function(){
                self.dispatchEvent(new Event('loadedmetadata'));
                self.dispatchEvent(new Event('durationchange'));
              });
            }
            get duration(){ return this._src ? DURATION : NaN; }
            get paused(){ return !this._playing; }
            get currentTime(){
              if (!this._playing) return this._pos;
              var t = this._pos + (performance.now() - this._start) / 1000;
              return t > DURATION ? DURATION : t;
            }
            set currentTime(v){
              var t = Number(v);
              this._pos = t < 0 ? 0 : (t > DURATION ? DURATION : t);
              this._start = performance.now();
              if (this._playing) this._arm();
              var self = this;
              later(function(){ self.dispatchEvent(new Event('seeked')); });
            }
            _arm(){
              if (this._timer !== null) clearTimeout(this._timer);
              var self = this;
              this._timer = setTimeout(function(){
                self._timer = null;
                self._pos = DURATION;
                self._playing = false;
                self.dispatchEvent(new Event('ended'));
              }, Math.max(0, (DURATION - this._pos) * 1000));
            }
            load(){}
            play(){
              if (!this._playing) {
                this._playing = true;
                this._start = performance.now();
                this._arm();
              }
              return Promise.resolve();
            }
            pause(){
              if (this._playing) {
                this._pos = this.currentTime;
                this._playing = false;
                if (this._timer !== null) clearTimeout(this._timer);
                this._timer = null;
              }
            }
            removeAttribute(name){
              if (name === 'src') this._src = '';
            }
          }
          window.Audio = SilentAudio;
        })();
        """
    }
}
