//
//  MaimaiSilentPreviewTests.swift
//  chafenqiTests
//
//  跳过音频：谱面时长估算、静音音频替身脚本、下载取消。
//

import XCTest
import JavaScriptCore
@testable import chafenqi

/// 线上 chart/11451 的原文（Transcend Lights[DX]，单 BPM 70 附近，音频实长 02:39.8）。
private let realMaidataBase64 = "JnRpdGxlPVRyYW5zY2VuZCBMaWdodHNbRFhdCiZ3aG9sZWJwbT03MAomYXJ0aXN0Peabsu+8muWwj+mrmOWFieWkqumDju+8j+atjO+8muOCquODs+OCsuOCreOCt+ODpeODvOOCv+ODvOOCugomYXJ0aXN0aWQ9NzkyCiZkZXM944Gv44Gj44G044O8CiZzaG9ydGlkPTExNDUxCiZnZW5yZT3jgqrjg7PjgrLjgq1DSFVOSVRITQomZ2VucmVpZD0xMDYKJmNhYmluZXQ9RFgKJnZlcnNpb249bWFpbWFpIERYIFVOaVZFUlNFIFBMVVMKJkNoYXJ0Q29udmVydGVyPU5lc2tvbAomQ2hhcnRDb252ZXJ0VG9vbD1NYWljaGFydENvbnZlcnRlcgomQ2hhcnRDb252ZXJ0VG9vbFZlcnNpb249MS4wLjkuMAomc21zZz1TZWUgaHR0cHM6Ly9naXRodWIuY29tL05lc2tvbC9NYWljaGFydENvbnZlcnRlciBmb3IgdXBkYXRlcwoKJmx2XzE9CiZkZXNfMT0KCiZsdl8yPTQuMAomZGVzXzI9CgombHZfMz03LjAKJmRlc18zPQoKJmx2XzQ9MTEuNQomZGVzXzQ957+g5qW85bGLCgombHZfNT0xMy41CiZkZXNfNT3jga/jgaPjgbTjg7wKCiZsdl82PQomZGVzXzY9CgoKJmlub3RlXzI9Cig3MCl7MX0sCnsxfTFoWzI6MV0sCnsyfTEsMSwKezF9OGhbMjoxXSwKezJ9OCwxLzgsCnsyfTIsMywKezJ9NCw1LAp7Mn02LDcsCnsyfTEvOCwxLzgsCnsyfTcsNy84LAp7Mn0yLDEvMiwKezJ9OCwxLzgsCnsxfTEtNFs4OjNdLAp7MX01LThbODozXSwKezR9MSwxLDEvMiwsCns0fTMsMywzLzQsLAp7NH02LDYsNS82LCwKezR9Nyw3LDEvOCwsCnsyfUIxL0I4LEIyL0I3LAp7Mn1CMy9CNixDMWYsCns0fTgsOCw3LDcsCns0fTYsNiw1LzYsLAp7NH00LDQsMywzLAp7NH0yLDIsMS8yLCwKezR9OCw4LDEsMSwKKDcwKXs0fTgsOCwxLzgsMS84LAp7Mn0yYi83YiwxeC00Wzg6M10sCnsxMn0sLCwsLDV4LThbODozXSwsLCwsLCwKezMyfSwsLCwsLCwsLCwsMXgtNVs4OjNdLCwsLCwsLCwsLCwsLCwsLCwsLCwsCns0fSw2eC0yWzg6M10sLCwKezZ9LDF4aFsxMjo1XSwsLCwsCnsxMn0sQjEvQjgsLCwsLCxCMi9CNywsLCwsCnsxMn0sQjMvQjYsLCwsLCxDMWYsLCwsLAp7MTJ9LDh4LCwsOCwsLDcsLCw3LCwKezEyfSw2LCwsNiwsLDUvNiwsLCwsCnsxMn0sNCwsLDQsLCwzLCwsMywsCnsxMn0sMiwsLDIsLCwxLzIsLCwsLAp7MTJ9LDMvNCwsLDMvNCwsLDMvNCwsLCwsCnsxMn0sNS82LCwsNS82LCwsNS82LCwsLCwKezEyfSw0Yi81YiwsLCwsLDYsLCw2LCwKezEyfSw3LCwsNywsLDgsLCw4LCwKezEyfSwxLzgsLCwxLzgsLCwyLCwsMiwsCnsxMn0sMywsLDMsLCw0LCwsNCwsCnsxMn0sNC81LCwsNC81LCwsMy82LCwsMy82LCwKezEyfSwyLzcsLCwxaFsxOjFdLzhoWzE6MV0sLCwsLCwsLAp7MX0sCnsxfSwKezF9LApFCgomaW5vdGVfMz0KKDcwKXsxfSwKezJ9M2hbMjoxXSw0LAp7Mn0yaFsyOjFdLDEsCnsyfTdoWzI6MV0sOCwKezJ9NmhbMjoxXSw1LAp7NH01LDUsNCw0LAp7NH0zLDMsMiwyLAp7Mn0xaFsyOjFdLDh4LAp7MTJ9MywsLDQsNCw0LDQsLCw1LzYsLCwKezEyfTYsLCw1LDUsNSw1LCwsMy80LCwsCnsxMn0yLCwsMSwxLDEsMSwsLDEvOCwsLAp7MTJ9NywsLDgsOCw4LDgsLCwxLzgsLCwKezR9QjIsQjMsQjQsQjUsCns0fUI2LEI3LEI4LCwKezR9M2hbNDoxXSw0aFs0OjFdLDVoWzQ6MV0sNiwKezR9NmhbNDoxXSw1aFs0OjFdLDRoWzQ6MV0sMywKezR9M2hbNDoxXSw0aFs0OjFdLDVoWzQ6MV0sNmhbNDoxXSwKezR9N2hbNDoxXSw4aFs0OjFdLDEsLAp7MX0xLTVbNDoxXSwKezEyfTR4LzV4LCwsM3gvNngsLCxDMWYsLCwsLDMsCnsxMn0zLCwyLDIsLDEsMSwsN3gvOHgsN3gvOHgsLDYsCnsxMn02LCw3LDcsLDgsOCwsMXgvMngsMXgvMngsLDMsCnsxMn0zLCw0LDQsLDUsNSwsNXgvNngsNXgvNngsLDcsCnsxMn03LCw4LDgsLDEsMSwsMXgvMngsMXgvMngsLCwKezEyfTMsMywzLDMvNCwsLDYsNiw2LDUvNiwsLAooNzApezEyfTcsNyw3LDcvOCwsLDEsMSwxLDEvOCwsLAp7MTJ9MmIvN2IsLCwsLCwzLzQsLCwyLDIsMiwKezEyfSwsMS84LCwsMS84LCwsNyw3LDcsLAp7MTJ9LDF4Lzh4LCwsMS84LCwsNyw3LDcsLCwKezEyfTEvOCwsLDEvOCwsLDIsMiwyLCwsMy80LAp7MTJ9LCw0LzUsLCw2LDYsNiwsLCwsCnsxMn0sOC00WzQ6MV0sLCwsLCwsLCwsLAp7MTJ9LDR4LzV4LCwsM3gvNngsLCxDMWYsLCwsLAp7MTJ9Niw2LCw3LDcsLDgsOCwsMXgvMngsMXgvMngsLAp7MTJ9MywzLCwyLDIsLDEsMSwsN3gvOHgsN3gvOHgsLAp7MTJ9Niw2LCw1LDUsLDQsNCwsM3gvNHgsM3gvNHgsLAp7MTJ9MiwyLCwxLDEsLDgsOCwsN3gvOHgsN3gvOHgsLAp7MTJ9LDYsNiw2LDUvNiwsLDMsMywzLDMvNCwsCnsxMn0sMiwyLDIsMS8yLCwsOCw4LDgsMS84LCwKezEyfSwyYi83YiwsLCwsLDQvNSwsLDMsMywKezEyfTMsMy80LCwsMiwyLDIsMS8yLCwsNyw3LAp7MTJ9Nyw3LzgsLCw1LzYsLCw0LzUsLCw2LDYsCnsxMn02LDUvNiwsLDcsNyw3LDcvOCwsLDIsMiwKezEyfTIsMS8yLCwsMS8yLCwsMy80LCwsNS82LCwKezEyfSw3LzgsLCwxeGhbNDo1XS84eGhbNDo1XSwsLCwsLCwsCnsxfSwKezF9LAp7MX0sCkUKCiZpbm90ZV80PQooNzApezF9LAp7MTJ9M2hbMToxXSwsLDQ+NlsxNjo1XSw0LDQsLCwsLCwsCnsxMn03aFsxOjFdLCwsNTwzWzE2OjVdLDUsNSwsLCwsLCwKezEyfTJoWzE6MV0sLCwxPDNbMTY6NV0sMSwxLCwsLCwsLAp7MTJ9OGhbNDoxXSwsLDUsNSw1LEMxZiwsLCwsLAp7MTJ9MS8ycTdbNjoxXSwxLzIsMS8yLCwsLDhoWzQ6MV0sLCw1LCwsCnsxMn04LzdwMls2OjFdLDcvOCw3LzgsLCwsMWhbNDoxXSwsLDUsLCwKezR9MmhbMjoxXS84aFs0OjNdLCwsMWIsCnsxMn0yaFs0OjFdLCwsNCw0aFs2OjFdLCw1aFs0OjFdLCwsNiw2LCwKezEyfTUvNz40WzQ4OjEzXSw1LzcsNS83LCwsLDFoWzQ6MV0sLCw1LCwsCnsxMn03aFs0OjFdLCwsNSw1aFs2OjFdLCw0aFs0OjFdLCwsMywzLCwKezEyfTQvMjw1WzQ4OjEzXSwyLzQsMi80LCwsLDhoWzQ6MV0sLCxDMWYsLCwKezR9MmhbNDoxXSxDMWYsMS84aFs0OjFdLEMxZiwKezEyfTctM1s2NDo5XSwsLEMxZiwsLDEsMSw4LDJiLzdiLCwsCnsxMn0yLzg8M1sxMjo1XSwyLzgsMi84LEMxLCwsMiwsMSwxaFs0OjFdLCwsCns0fTNoWzQ6MV0sNWhbNDoxXSw3aFs0OjFdLDgsCnsxMn03LzE+NlsxMjo1XSwxLzcsMS83LEMxLCwsNywsOCw4aFs0OjFdLCwsCns0fTZoWzQ6MV0sNGhbNDoxXSwyaFs0OjFdLDEsCnsxMn00LTFbNjoxXSw0LDQsLCwsOC01WzY6MV0sOCw4LCwsLAp7MTJ9ND4xWzY6MV0sNCw0LCwsLDh4LDgsNywyYi82YiwsLAp7MTJ9OC0zWzY6MV0qLTVbNjoxXSw4LDgsLCwsNCwzLzUsMi82LDFiLzdiLCwsCnsxMn0yPDdbNjoxXS82PjNbNjoxXSwyLzYsMi82LCwsLDQvOCwxLzUsMi82LDN4Lzd4LCwsCnsxMn0xLTRbNjoxXSotNls2OjFdLDEsMSwsLCw1LDQvNiwzLzcsMmIvOGIsLCwKezEyfTF3NVs2OjFdLDEsMSwsLCw4PDVbNjoxXSo+M1s2OjFdLDgsOCwsLCwKezR9MmhbNDoxXSxDMWYsN2hbNDoxXSxDMWYsCig3MCl7MTJ9Mi84PDNbNDoxXSwyLzgsMi84LCwsLDEtNVs5NjoxM10sLCw4PDVbNjoxXSo+M1s2OjFdLCwsCnsxMn0sLCwsLCwyLDJoWzM6MV0sLDMsLDQsCnsxMn00aFsxMjo1XSwsNSw1LCw2LDZoWzY6MV0sLDcsLDgsOCwKezEyfTEvNywyYi82YiwsLDcsN2hbMzoxXSwsOCwsMSwxaFsxMjo1XSwsCnsxMn0yLDIsLDMsM2hbMzoxXSwsNCwsNSw1aFs2OjFdLCw2LAp7MTJ9NiwsNC81LDQvNSwsMy82LCxDMWZoWzI6MV0vQjYvQjcsLCwsLAp7MTJ9LDhoWzE6MV0sLCwsLCwsLCwsLAp7MTJ9LDIsLCw3LzNxcTVbMTY6NV0sLCw2eCwsLCwsCnsxMn0sNS0yWzY6MV0qLThbNjoxXSw1LDUsLCwsMSwyLzgsMy83LDRiLzZiLCwKezEyfSwzPDZbNjoxXS83PjJbNjoxXSwzLzcsMy83LCwsLDEvNSw0LzgsMy83LDJ4LzZ4LCwKezEyfSw1Yi0yWzY6MV0qLThbNjoxXSw1LDUsLCwsMSwyLzgsMy83LDRiLzZiLCwKezEyfSw4dzRbODoxXSw4LDgsLCwsMTw2WzY6MV0qPjRbNjoxXSwxLDEsLCwKezEyfSw3aFs0OjFdLCwsQzFmLCwsMmhbNDoxXSwsLEMxZiwsCnsxMn0sNy8xPjZbNDoxXSwxLzcsMS83LCwsLDgtNFs5NjoxM10sLCwxPDZbNjoxXSo+NFs2OjFdLCwKezEyfSwsLCwsLCw4Lzc8NFs2OjFdLDcvOCw3LzgsLCwKezEyfSwzLzI8N1s2OjFdLDIvMywyLzMsLCwsNi81PjJbNjoxXSw1LzYsNS82LCwsCnsxMn0sMWhbNDoxXSwsLEMxZiwsLDg8NVs2OjFdKj4zWzY6MV0sOCw4LCwsCnsxMn0sMy04Wzg6MV0vNS04Wzg6MV0sMy81LDMvNSwsLCwxLTRbNjoxXSotNls2OjFdLDEsMSwsLAp7MTJ9LDM+OFs2OjFdLzU8OFs2OjFdLDMvNSwzLzUsLCwsOHYzWzY6MV0qdjVbNjoxXSw4LDgsLCwKezEyfSw0PjRbMToxXSo8NFsxOjFdLDQsNCw0YiwsLCwsLCwsCnsxfSwKezF9LAp7MX0sCkUKCiZpbm90ZV81PQooNzApezF9LAp7NH0xPjZbNDoxXSw3LDg8M1s0OjFdLDIsCns0fTE+Nls0OjFdLDYsN2hbNDoxXSw1LAp7NH04PDNbNDoxXSwyLDE+Nls0OjFdLDcsCnsxMn04PDNbNDoxXSwsLDMsLCwyLDIsOCw4PDVbMTI6MV0sLDUsCnsxMn00PjFbMTI6MV0sLDYsNjwxWzEyOjFdLCwyLDMtN1sxMjoxXSw0LDQsNS04WzEyOjFdLCwxLAp7MTJ9Mi04WzEyOjFdLDMsNCw1LTNbMTI6MV0sNiw3LDgtNlsxMjoxXSwyLDIsMXc1WzEyOjFdLCwsCnsxfSwKezI0fTM8NlsxMjoxXSwsMiwyLCw3LDcsLDgsLDgsLDM+MVsxMjoxXSwsLDQsNCwsNSwsLCw1LCwKezI0fTQvNj4zWzEyOjFdLCw3LDcsLDIsMi02WzEyOjFdLCwxLCwxLCwyPDdbMTI6MV0qPjVbMTI6MV0sLCwsOCwsLCwsLCwsCnsyNH02PjNbMTI6MV0sLDcsNywsMiwyLCwxLCwxLCw2PDhbMTI6MV0sLCwsNCwsNSwsNSwsNCwsCnsyNH0zPDZbMTI6MV0sLDIsLDIsLDctM1sxMjoxXSwsOCwsOCwsMywsLDIsMmhbMTI6MV0sLEMxZi9CNC9CNSwsLCwsLAp7MjR9Mi84LDIvOCwsMy83LCw0LzYsNC82aFs2OjFdLCw1LCw4LCwxLzcsMS83LCwyLzYsLDMvNSwzaFs2OjFdLzUsLDQsLDEsLAp7MjR9Mi84LDIvOCwsMy83LCw0LzYsNmhbMTI6MV0vNC04Wzg6MV0sLDUsLDMsLDE+NVs4OjFdLCwxLCwxLCw2LCwsLCwsCnsyNH03PjJbMTI6MV0sLDUsNSwsMywzLCw0LCw1LCw3PDVbMTI6MV0sLDgsOCwsMywzLTdbODoxXSwsNCwsNCwsCnsxMn0sNSw1LDYtMlsxMjoxXSw3LDcsNj4zWzEyOjFdKjwxWzEyOjFdLCw1LCwsLAp7MjR9Mjw3WzEyOjFdLCwsNCw0LCw2LCwsLDQsLDI+NFsxMjoxXSwsLDYsNiwsNywsOCwsOCwsCnsyNH03LTJbMTI6MV0sLCw1LDUsLDM+NFs0OjFdLCw0LCw1LCw1LCwsLCwsLCwsLCwsCnsyNH00LzYsNC82LCwzLzcsLCwyaFs2OjFdLzgsLDQsLDQsLDMvNSwzLzUsLDIvNiwsLDEvN2hbNjoxXSwsNSwsMywsCnsyNH0xYi84YiwsLDJiLzNiLCwsNGIvNWIsLCw2Yi83YiwsLDEvOCwxLzgsLEIyL0IzL0I2L0I3LCw0eC81eCw1eC80eD4xWzEyOjFdLDR4LzV4LCwsNiwsCnsyNH00Yjw3WzEyOjFdLCw1LDUsNSwsNHFxMVs0OjFdLCwxLCwzLCw1LThbMTI6MV0sLDgsLDYsLDViPjJbMTI6MV0sLDMsLDMsLAp7MTJ9NTw4WzEyOjFdLDgsNiw1LzFwcDRbNDoxXSwyLDIsOCw3LDYsNTw4WzEyOjFdLDYsMywKezI0fTU+MlsxMjoxXSwsNCw0LDQsLDVwcDhbNDoxXSwsOCwsNiwsNC0xWzEyOjFdLCwxLCwzLCw0Yjw3WzEyOjFdLCw2LCw2LCwKezEyfTQ+MVsxMjoxXSwzLDMsNC81cHA0WzQ6MV0sNiw2LDFwcDhbNDoxXSwsLCwsLAp7MTJ9Ni00WzEyOjFdLDUsNSwyLThbMTI6MV0sMywzLDVwNFs0OjFdLDQsNCw2LCwsCig3MCl7MTJ9LDMvNiw0LzUsND4xWzEyOjFdLzU8OFsxMjoxXSwzLzYsMy82LDQtOFsxMjoxXS81LTFbMTI6MV0sLCw0PjVbNDoxXS81PDRbNDoxXSwsLAp7MTJ9NHgvNXgsLCwsLCwxLTRbMTI6MV0sMS02WzEyOjFdLDMvNywsLDUtMlsxMjoxXSwKezEyfTUtOFsxMjoxXSw1LTFbMTI6MV0sLCwsOC01WzEyOjFdLDgtM1sxMjoxXSwyLzYsLCw0PjhbODoxXSo8OFs4OjFdLDIvNiwKezEyfTIvNiwsLCw4LTVbMTI6MV0sOC0zWzEyOjFdLDIvNiwsLDQtMVsxMjoxXSw0LTdbMTI6MV0sNC04WzEyOjFdLAp7MTJ9LCwsMS02WzEyOjFdLDEtNFsxMjoxXSwzLzcsLCw1LTJbMTI6MV0sNS04WzEyOjFdLDUtMVsxMjoxXSwsCnsxMn0sLDg+M1sxMjoxXSw4PDVbMTI6MV0sOC00WzEyOjFdLCwsLCwsQzFoWzQ6MV0sLAp7MX0sCnsyNH0sLEMxL0I3L0U3L0I4L0U4LCwsQjEvRTEvQjIvRTIvRTMsLCxCMy9CNC9FNC9CNS9FNS9CNi9FNiwsLEMxZiwsLDJ4Lzd4LDJ4Lzd4LCwzLzYsLDEvOCwxLzg8NVsxMjoxXSwsNC81LCwKezI0fTIsLDhiPjNbMTI6MV0sLDEsMSwxLCw4cXE1WzQ6MV0sLDcsLDcsLDQtMVsxMjoxXSwsMSwsMywsNGI8N1sxMjoxXSwsNiwsCnsyNH02LCw0PjFbMTI6MV0sLDIsMiwyLCw0LzVwcDhbNDoxXSwsNywsNywsNCwsMywsMiwsMT40WzEyOjFdLCwyLzcsLAp7MjR9Mi83LCwxPDZbMTI6MV0sLDgsOCw4LCwxcHA0WzQ6MV0sLDMsLDMsLDUtOFsxMjoxXSwsOCwsNiwsNWI+MlsxMjoxXSwsMywsCnsyNH0zLCw1PDhbMTI6MV0sLDcsNyw3LCw1LzFwcDhbNDoxXSwsMiwsMiwsNXBwNFs0OjFdLCwsLCwsLCwsLAp7MjR9LCwyLThbMTI6MV0sLDEsMSwxLCw2LTRbMTI6MV0sLDcsNyw3LCwxcDhbNDoxXSwsOCw4LDgsLDIsLCwsCnsxMn0sLDIvNywxLzgsMT40WzEyOjFdLzg8NVsxMjoxXSwyLzcsMi83LDEtNVsxMjoxXS84LTRbMTI6MV0sLCwxPjhbNDoxXS84PDFbNDoxXSwsCnsyNH0sLDF4Lzh4LCwsLCwsLCwsLCwsM3FxNFs0OjFdLCw0LDQsLDYsNiwsNSwsCnsyNH02LCw3cHA1WzQ6MV0sLDUsNSwsMywzLCw0LCwzLCwzcHAyWzQ6MV0sLDQsNCwsNiw2PDFbMTI6MV0sLDcsLAp7MjR9NywsNi0zWzEyOjFdLCw1LCw1LCwxLCwxLCwxLCw2cHA1WzQ6MV0sLDUsNSwsMywzLCw0LCwKezI0fTMsLDJxcTRbNDoxXSwsNCw0LCw2LDYsLDUsLDYsLDZxcTdbNDoxXSwsNSw1LCwzLDM+OFsxMjoxXSwsMiwsCnsxMn0yLDNWNTFbNjoxXSw2LDYsOCw3LDYsM1Y1MVs2OjFdLDEsMSw4LDcsCnsxMn02LDV3MVsxOjFdLDQvNiwyLzgsNWIsLCwsLCwsLAp7MX0sCnsxfSwKezF9LApFCgoKCgo="

final class MaimaiSimaiDurationTests: XCTestCase {
    private func est(_ body: String, level: Int = 1, header: String = "") -> Double {
        MaimaiSimaiDuration.estimate(maidata: header + "&inote_\(level + 2)=\n" + body, levelIndex: level)
    }

    func testSingleBPM() {
        // 8 commas at 240/(120*4) = 0.5s each -> 4s, +3 tail.
        XCTAssertEqual(est("(120){4}1,,,,,,,,\nE"), 7, accuracy: 1e-9)
    }

    func testBPMChangeMidChart() {
        // 4 commas at 120/{4} (0.5s) = 2s, then 4 commas at 240/{4} (1s... 240/(240*4)=0.25s) = 1s.
        XCTAssertEqual(est("(120){4}1,,,,(240)1,,,,E"), 2 + 1 + 3, accuracy: 1e-9)
    }

    func testFixedIntervalOverridesAndDivisionClearsIt() {
        XCTAssertEqual(est("(120){#0.5}1,,,,{4},"), 4 * 0.5 + 0.5 + 3, accuracy: 1e-9)
    }

    func testFirstOffsetIsAdded() {
        XCTAssertEqual(est("(120){4}1,,E", header: "&first=1.5\n"), 1.5 + 1.0 + 3, accuracy: 1e-9)
    }

    func testBracketContentsIgnored() {
        // The colon / digits / commas-free in [4:1] must not change timing.
        XCTAssertEqual(est("(120){4}1h[4:1],2-5[8:3],E"), 1.0 + 3, accuracy: 1e-9)
    }

    func testCommentsAreStripped() {
        XCTAssertEqual(est("(120){4}1,|| ignored , , , E\n2,E"), 1.0 + 3, accuracy: 1e-9)
    }

    func testStopsAtE() {
        XCTAssertEqual(est("(120){4}1,,E,,,,,,"), 1.0 + 3, accuracy: 1e-9)
    }

    func testOnlyRequestedInote() {
        let text = "&inote_2=\n(120){4}1,,,,E\n&inote_3=\n(120){4}1,,,,,,,,E\n"
        XCTAssertEqual(MaimaiSimaiDuration.estimate(maidata: text, levelIndex: 0), 2 + 3, accuracy: 1e-9)
        XCTAssertEqual(MaimaiSimaiDuration.estimate(maidata: text, levelIndex: 1), 4 + 3, accuracy: 1e-9)
    }

    func testMissingBPMOrChartFallsBackTo180() {
        XCTAssertEqual(est("{4}1,,,E"), 180)
        XCTAssertEqual(MaimaiSimaiDuration.estimate(maidata: "&inote_2=(120){4}1,E", levelIndex: 4), 180)
    }

    func testRealChartIsCloseToAudioLength() throws {
        let text = String(decoding: try XCTUnwrap(Data(base64Encoded: realMaidataBase64)), as: UTF8.self)
        let d = MaimaiSimaiDuration.estimate(maidata: text, levelIndex: 1)
        XCTAssertEqual(d, 159.8, accuracy: 15)
    }
}

final class MaimaiSilentAudioScriptTests: XCTestCase {
    private func makeContext() throws -> JSContext {
        let ctx = try XCTUnwrap(JSContext())
        ctx.exceptionHandler = { _, e in XCTFail("js exception: \(String(describing: e))") }
        ctx.evaluateScript("""
        var window = this;
        var __now = 0;
        var performance = { now: function(){ return __now; } };
        var __timers = []; var __tid = 0;
        function setTimeout(f, ms){ __tid++; __timers.push({id: __tid, f: f, ms: ms || 0}); return __tid; }
        function clearTimeout(id){ __timers = __timers.filter(function(t){ return t.id !== id; }); }
        function __flush(maxMs){ var ran = true; while (ran) { ran = false; for (var i = 0; i < __timers.length; i++) { var t = __timers[i]; if (t.ms <= maxMs) { __timers.splice(i, 1); t.f(); ran = true; break; } } } }
        function Event(type){ this.type = type; }
        function EventTarget(){ this._l = {}; }
        EventTarget.prototype.addEventListener = function(t, f){ (this._l[t] = this._l[t] || []).push(f); };
        EventTarget.prototype.removeEventListener = function(t, f){ this._l[t] = (this._l[t] || []).filter(function(x){ return x !== f; }); };
        EventTarget.prototype.dispatchEvent = function(e){ (this._l[e.type] || []).slice().forEach(function(f){ f(e); }); return true; };
        """)
        ctx.evaluateScript(MaimaiChartPreviewInjection.silentAudioScript(duration: 100))
        return ctx
    }

    func testAudioReportsInjectedDurationAfterSrcSet() throws {
        let ctx = try makeContext()
        ctx.evaluateScript("""
        var a = new Audio(); var seen = [];
        a.preload = 'auto';
        a.addEventListener('durationchange', function(){ seen.push('dc'); });
        a.addEventListener('loadedmetadata', function(){ seen.push('lm'); });
        var before = a.duration; a.src = '../audio/x.mp3'; a.load();
        var syncSeen = seen.length;
        """)
        XCTAssertTrue(ctx.evaluateScript("isNaN(before)").toBool())
        XCTAssertEqual(ctx.evaluateScript("syncSeen").toInt32(), 0, "events must be asynchronous")
        ctx.evaluateScript("__flush(0)")
        XCTAssertEqual(ctx.evaluateScript("seen.sort().join(',')").toString(), "dc,lm")
        XCTAssertEqual(ctx.evaluateScript("a.duration").toDouble(), 100, accuracy: 1e-9)
        XCTAssertTrue(ctx.evaluateScript("a.paused").toBool())
    }

    func testPlayAdvancesClockPauseFreezesSeekDispatches() throws {
        let ctx = try makeContext()
        ctx.evaluateScript("var a = new Audio(); a.src = 'x'; __flush(0); var p = a.play(); var isP = p && typeof p.then === 'function'; var seeked = 0; a.addEventListener('seeked', function(){ seeked++; });")
        XCTAssertTrue(ctx.evaluateScript("isP").toBool())
        XCTAssertFalse(ctx.evaluateScript("a.paused").toBool())
        ctx.evaluateScript("__now = 2500;")
        XCTAssertEqual(ctx.evaluateScript("a.currentTime").toDouble(), 2.5, accuracy: 1e-9)
        ctx.evaluateScript("a.pause(); __now = 9000;")
        XCTAssertEqual(ctx.evaluateScript("a.currentTime").toDouble(), 2.5, accuracy: 1e-9)
        ctx.evaluateScript("a.currentTime = 40; ")
        XCTAssertEqual(ctx.evaluateScript("seeked").toInt32(), 0)
        ctx.evaluateScript("__flush(0)")
        XCTAssertEqual(ctx.evaluateScript("seeked").toInt32(), 1)
        XCTAssertEqual(ctx.evaluateScript("a.currentTime").toDouble(), 40, accuracy: 1e-9)
        ctx.evaluateScript("a.play(); __now = 9000 + 1000;")
        XCTAssertEqual(ctx.evaluateScript("a.currentTime").toDouble(), 41, accuracy: 1e-9)
    }

    func testEndsAtDurationAndClamps() throws {
        let ctx = try makeContext()
        ctx.evaluateScript("var a = new Audio(); a.src = 'x'; __flush(0); var ended = 0; a.addEventListener('ended', function(){ ended++; }); a.currentTime = 99; __flush(0); a.play(); __now = 5000;")
        XCTAssertEqual(ctx.evaluateScript("a.currentTime").toDouble(), 100, accuracy: 1e-9)
        ctx.evaluateScript("__flush(1e9)")
        XCTAssertEqual(ctx.evaluateScript("ended").toInt32(), 1)
        XCTAssertTrue(ctx.evaluateScript("a.paused").toBool())
        ctx.evaluateScript("a.removeAttribute('src');")
    }
}

final class MaimaiAudioCancelTests: XCTestCase {
    func testCancelledDownloadThrowsAndLeavesNoPartFile() async throws {
        final class Slow: URLProtocol, @unchecked Sendable {
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func startLoading() {
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "audio/mpeg", "Content-Length": "1000000"])!
                client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(repeating: 1, count: 200_000))
                // Never finishes: the test cancels.
            }
            override func stopLoading() {}
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cancel-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Slow.self]
        let store = MaimaiPreviewResourceStore(session: URLSession(configuration: config), rootDirectory: root,
                                               supportDirectory: root, baseURL: URL(string: "http://example.test/p/")!)
        let task = Task { try await store.audioFile(musicId: 7) { _ in } }
        try await Task.sleep(nanoseconds: 300_000_000)
        task.cancel()
        do { _ = try await task.value; XCTFail("expected throw") }
        catch { XCTAssertTrue(error is CancellationError, "got \(error)") }
        let left = (try? FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("audio").path)) ?? []
        XCTAssertTrue(left.isEmpty, "found \(left)")
    }
}
