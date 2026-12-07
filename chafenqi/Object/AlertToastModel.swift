//
//  AlertToastModel.swift
//  chafenqi
//
//  Created by 刘易斯 on 2023/5/6.
//

import Foundation
import SwiftUI
import AlertToast

class AlertToastModel: ObservableObject {
    @Published var show = false
    
    @Published var toast = AlertToast(displayMode: .hud, type: .regular){
        didSet {
            show = true
        }
    }
    
    @Published var alertShow = false
    @Published var alert = Alert(title: Text("")) {
        didSet {
            alertShow.toggle()
        }
    }

    func present(_ newToast: AlertToast) {
        toast = newToast
        show = true
    }
    
    static var shared = AlertToastModel()
}
