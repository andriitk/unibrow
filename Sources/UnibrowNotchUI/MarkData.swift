// Written by scripts/make-marks.py from marks/*.json. Do not edit.

extension NotchMark {
    /// Every mark, per state in the menu's order; the first is the state's default.
    static let drawings: [Drawing] = [
        Drawing(
            mark: NotchMark(status: .needsYou, name: "question", title: "Question"),
            color: 0xFF9F0A, side: 14, milliseconds: 80, repeats: true, still: 0,
            order: [0, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            packed: "3c6BCQAgCARA91/KBVrABRzABerf0KIReog8/CCRN5OJG0UMeYUVeMK1e5C1uGrls3GaXEG+dwQkzqCWEEM4N7QAffHrkwU="),
        Drawing(
            mark: NotchMark(status: .needsYou, name: "call", title: "Call"),
            color: 0xFF9F0A, side: 14, milliseconds: 80, repeats: true, still: 1,
            order: [0, 1, 1, 2, 2, 3, 4, 5, 6, 7, 8, 0, 1, 1, 2, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9],
            packed: "tZXRrcMgDEUzIHMwB2uwhhfIAl6ABTJAFqAYX4Pz6M9TiqXGObpyzPmoOI5/FPvWnrUVkDvU0gnRzf0VdJ0Hwvu+Lz5t7mA+T/dR13ZU9a2aQ1WCQ52RONRB4qAhHDAHh7pu+OWZccZHogeo1gHNwZE4TBIHJTjYV9TB6OvCF07kX+mRdLpaDRLo5xxUHsRkVEphGtSe1p+76etB3lbwLZhDUIJDmJE4hEHioCEcMAeHsG7YUtG3aA5RCQ5xRuIQB4mDhnDAHBziumFLJd+SOSQlOKQZiUMaJA4awgFzcEjrhi2VfcvmkJXgkGckDnmQOGgIB8zBIa8bthT5Ruagf0hzoBmJAw1ifW0/OGAODrRu2FJ/7zh1wF0FB55ROe2OMwcN4WB3nDq8uOM+"),
        Drawing(
            mark: NotchMark(status: .needsYou, name: "bell", title: "Bell"),
            color: 0xFF9F0A, side: 14, milliseconds: 80, repeats: true, still: 0,
            order: [0, 1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 5, 6, 1, 3, 4, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            packed: "Y2AAgf//GRDg/38k7v//SNz//5G5RPA+oXA+PUPwgJybKJwz+xkYIiHABwgcGLCAmzfPnEHigrQgO5vKfqCNJ4a+H/D6YIikJTr7gTbZgb5piUZ+wOuLIVIu4fADAA=="),
        Drawing(
            mark: NotchMark(status: .needsYou, name: "hand", title: "Hand"),
            color: 0xFF9F0A, side: 14, milliseconds: 80, repeats: true, still: 0,
            order: [0, 0, 1, 1, 1, 0, 0, 2, 2, 2, 0, 0, 1, 1, 1, 0, 0, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            packed: "vdHRCcAwCATQ238cF8gCLpAFMoALGLVVSD9KKKRHPu7h1xHAo4qMVX+ySB+3zi9qJRngSxaR0ZnicKNR9gABEj1gQvQEwNYLgNfClxF78hE/bTj8Dac3TA=="),
        Drawing(
            mark: NotchMark(status: .needsYou, name: "dot", title: "Dot"),
            color: 0xFF9F0A, side: 28, milliseconds: 80, repeats: true, still: 0,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9, 8, 7, 6, 5, 4, 3, 2, 1],
            packed: "7ZhhjawwFIUxgIEKGAMYQMAYWANjAAMIqIEaqIBroAZqoAYqAAM8mEcK57a3IZMJ2U04f7+ctrT9dmGa5q/locM8B9MVkJ632JYjmlN8K7TWEM41Q55ijRUDsunIZhZ1ktXGNMjckXXIfuABrVhrmtbvKCi2n23aUKfyg3jStKzQ/QhHqFRz53s++F/vg799uH24zodp8mUfpi0m92FKca3QWmNxrgnSizVW9Mjg7jI0qZOsNqZBBG52yPCOQpH74HaU+2BTq3C5+zel24drfIiT10UfouiD/cyH+BUf4pHF7/gQK2up+fCUfSDZBy/7QEUflqeM9Lx9uMCH0cXoij6McYvOfYgp1AqtNYb5AOnFGis6ZAF8YFEnWW1MjQzc7JA9G7HIfaAd5T6Y1Cr5YMKyQnv7cIkPFAKNRR/CltwHE1IyH8IhzIcA6cUaKxIyD9/aLOokq41ZW0uHjPlwRJb7sCOX+5BaRR/8skJz+3CFD4P1vuzD4LeMmQ/ap/CP7cEfonEuD+nFGitaZPBi7lnUSUaMgQ+I0AdkeEdHsba+Eu0o+yfQpg01JR+0W8ntwzU+OGeHR8kHt6Xgg0vhHxeDO2TEuRykE2usaJGBDwzBX94aq43J1qIrz9CjD0fEfTA7yn6wa0dpO98Ovqnubx8u8OFlyJmiDy/azmjIzmiUfXhVfCDZh1fFB4MMXszpQx9qY37swyDWTvugiz4sT0m3D1dELT6Q5MOWgg+Uwg/wRYegD4ognVhjRYMMXsyJRZ1kbEz0obKWBzLmwxFxH/SOTO6DtJ3/fbDrMv6gD/8A"),
        Drawing(
            mark: NotchMark(status: .failed, name: "cracked", title: "Cracked"),
            color: 0xFF5A52, side: 14, milliseconds: 60, repeats: false, still: 25,
            order: [0, 1, 2, 1, 2, 0, 3, 4, 5, 6, 7, 8, 8, 9, 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11],
            packed: "3dXRDcMgDATQ23+pLMACLMAALHA1BmO7rVQ1/SpIQVySD54OCeB5UEcK7DGw1xAkXSG1mHornrp8ktR0rUESWh/rFYBaaykWgEsHvh0HEE4pYj7/XMSLQeYew1kGnc0wXx1l0B/dABxnkN26YYdTDECJ2757P7iB0cBoYDIwGZgMTIZ1lGzbepTcULPh+sWQrgoT2bWhoh22CEnELKKJzGCtTIMh1OCtjPlOK28MC7GvvoHwMBAeBoKpFqZadg+rlmVY+56GjdDpM+IB"),
        Drawing(
            mark: NotchMark(status: .failed, name: "meteor", title: "Meteor"),
            color: 0xFF5A52, side: 14, milliseconds: 60, repeats: false, still: 25,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11],
            packed: "zZZRkcMwDERFswRCIAQMwARKwABCQAREQAQEwARylh3b0l2mcx9tGn1lfzr7Rqt1AdrsZYSgj4gQDgWIRtx1dscgKnjYZmEyEHcFagxoVB4Mec8FaBI5ILgNUEXI5NV2BiTZARHRXSCqayYjdoFkgBjTsRMLBB4I6JsxU5/QrZ0spaQs2aVsQ+V5+ywOCC8HKq7wV3jiXApDijZl6eSIsgNqRXBts6nH7dkhikfcwkwZYwymvpLFQwtEtggmA5VfuKAIYugIlagvRb0lTdlg0JRVorYUtCsSkzIDpEVglkKfupuwPuMroOWwVt+NsHbXHshlTmzmTBFI/tDdqKuWF2gfg+hI2aOfjd7NspgimEDlkbSZQ3tEPXPggVj/ELwLqNiqZjrRANKvAvQYRAWoMvQiGAy1CP6TMvt+qjh9P/koAuaqQhuus7r5LgN3BvYM/KfMXjH8AA=="),
        Drawing(
            mark: NotchMark(status: .failed, name: "flatline", title: "Flatline"),
            color: 0xFF5A52, side: 14, milliseconds: 60, repeats: false, still: 33,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20],
            packed: "3dTRDoQgDETR/v9P300QI0NY2LIqVmLSzIPBQy1mvQVl7SRy2iqWk+WE7TU9aaW6vZKra8e8xVGvJFhJ2L+5ReBugrUSmoYEhMAFhJoyTGgaExACDyJUXTCrZoKvM9Hp9CkERumYiVmC99DchLNupncT8PXd+0ONrb+mqZNc/2mrDf9dq42EpkAGmdgyeXrdTbcbEANTOy43IAZiGhADMQ2IgZgGxEBMA2IgpgExENOAGIhpQAzMGj4="),
        Drawing(
            mark: NotchMark(status: .failed, name: "skull", title: "Skull"),
            color: 0xFF5A52, side: 14, milliseconds: 60, repeats: false, still: 25,
            order: [0, 1, 2, 3, 4, 5, 5, 5, 5, 5, 6, 6, 5, 5, 6, 6, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
            packed: "Y2AYOuA/GCCzgeDTIHPLfwR4hsGDygMpDN5gcgsS7yZUH5D69OnZTbgElAPhwjlD1J2fPjE8e8ZwZv9QdjVQzc0zDPv3D2lXD8l0jdNHAA=="),
        Drawing(
            mark: NotchMark(status: .failed, name: "stop", title: "Stop"),
            color: 0xFF5A52, side: 14, milliseconds: 60, repeats: false, still: 13,
            order: [0, 0, 0, 1, 2, 3, 4, 4, 4, 4, 4, 4, 4, 4],
            packed: "1c+7DcAgEAPQ23+pLMACLOABvAC5j0JwkVRJgRt4AlmymWbMCAafRRUWUYV+yzHl39BbiYyXdpgxgoTLgLwXXvPdhjio2m1DllG12YZqo2qvDVed6qcNJw=="),
        Drawing(
            mark: NotchMark(status: .working, name: "globe", title: "Globe"),
            color: 0x5C9EFF, side: 14, milliseconds: 75, repeats: true, still: 6,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71],
            packed: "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"),
        Drawing(
            mark: NotchMark(status: .working, name: "dot-globe", title: "Dot Globe"),
            color: 0x5C9EFF, side: 28, milliseconds: 75, repeats: true, still: 2,
            order: [0, 1, 2, 3, 4, 5, 6, 7],
            packed: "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"),
        Drawing(
            mark: NotchMark(status: .working, name: "orbits", title: "Orbits"),
            color: 0x5C9EFF, side: 28, milliseconds: 65, repeats: true, still: 3,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19],
            packed: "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"),
        Drawing(
            mark: NotchMark(status: .working, name: "ring", title: "Ring"),
            color: 0x5C9EFF, side: 28, milliseconds: 100, repeats: true, still: 4,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
            packed: "7ZrBDQIhEAAp8LqxDauxG6tRNqtxw4GJx46A7j58OJGQMJOgZ0oytzwpbXmer68h2OdzzVN7X1Ym2NF9XvK01iTY0X2e87TWJFjf6Z/ytFwimJphDWZZeDbaM7WhvibB+k7fWluuRjA1wxrMsvBstGetz26P8WZr9aBmWINZ5ueZlEawX/csenjH1AxrMMv8zk9KI5j3PqUxgkUPHLMGs8zv/KQ0gkW3c3Q7sgdrMMv8zk9KI1h0O0e3e5fKumj2jf78zk9KI1h0O0e3drdqbVkXx1bsYZXvqdFtz1hry7oIFj382+82rTu9NEawvtO31pZ1ESx6oD2TNQnWZ1h9zZme99sbl1pb1kWw+XsIz3z3ucrzfnvjsv+woNgd"),
        Drawing(
            mark: NotchMark(status: .working, name: "asterisk", title: "Asterisk"),
            color: 0x5C9EFF, side: 28, milliseconds: 120, repeats: true, still: 4,
            order: [0, 1, 2, 3, 4, 5, 4, 3, 2, 1],
            packed: "7ZddlYQwDIUxUAMVUAMYQAAGMIABDCAAAxhAAAYwUAM1gIAayNKUhfKTO8yc3X3aPOyZ4Rs6ucmdkM2y/+BoWxE1RI14G5FwY9NORFPb3N8Uo32PoTNhLlgD0v4f74eqayUxS2QFlIeu5/fMBGaErwtM+kJP5KVcHJGTWPCZxHqi/pK8OXvQrFLUIplmO/bNQDQ0/WDn5YLlhGu6jfoVQ2eiXLCGJ9pRzUCtUY9Qb5EnkJegB/88nFiyTBPpt1g55inLx3JnI/liZ4WnMamkZxjZgnxa1YIhs/gyO8PArijCiqi6QQw5jkjHqCKr1rff7roL94qhM2EurzQA7aBmqNaoR6i3n/rlgQd/JbScSlbXMuuHH/8dlUtvz339Hg7dPgfV2sLKT7Ve5yDPF11PvkpsZFsTZh0p00wHQ5kwhYn/sFvn1BTmYOD5OPB0At1ZiJpEhBg4E+SSaJhPGlbt6kZ7WjN3qhmqNerRQ1/Pn3kJeRB599MAz6MBPMdCC6RsZrD3uJtnsTHb890dr/A6oFLPq21B0OyfIn4oDKvCbUmpOFQ7FfcJ1cURG5OKnyOXL3tIl69vtr6Xli/Y9adC9jDrymm353SZgsUYyXid5YDJZ8q5AA1IO6oZqjXsEeztE08gLyEPZr+wS9XWtfK/auJyyiNJEBj7oaVVcRllp93Skiuj9Ci+dGTjk1rzWRWPLM6FFwuvt/RCC3lBb0Lz+EXCyEZmKWFmXUDIp7PXx+6W83Wzmct9LziS416gu+3muTvJl5l8JsgFadi0V1ftqGao1qhHsLdPPIG8hDyIvHuJLw=="),
        Drawing(
            mark: NotchMark(status: .finished, name: "flag", title: "Flag"),
            color: 0x4CD964, side: 14, milliseconds: 60, repeats: false, still: 33,
            order: [0, 1, 2, 3, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6, 7, 8, 9, 10, 11, 12, 13, 6, 7, 8, 9, 5, 5, 5, 5, 5],
            packed: "xZTRDYAwCERv/0EcwAUYDa2mtWjhC04+jCRg71UOoCK0hcj5cDNbOTK54q6UEfO7yL6JSf9XbSu5DFmqTYauuYqhRrU5oYCBoTqfga+6hKE1ZDOoshlQwCBUBh0oibM0VXL8gP7z18oCBrh+ePpInu4fd243YIDr6dHH2ku5W2q2GnG3BgwIGDRgAJEBn3l533zAoGuGaYzyGQ4="),
        Drawing(
            mark: NotchMark(status: .finished, name: "trophy", title: "Trophy"),
            color: 0x4CD964, side: 14, milliseconds: 60, repeats: false, still: 31,
            order: [0, 1, 2, 3, 4, 5, 5, 6, 6, 6, 6, 6, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 6, 6, 6, 6, 6, 6, 6, 6],
            packed: "7ZXBDcMgDEVZ09t0AC+QabJAFmABBvACNIAN3zn0lKJQlVOfUMp/MjYh/Ne9K9sShCwc8sAtvBzxc5Ndco7vNoY/3R6f7BJTD+soK+aUBJBSimunTjHG49j3hVOH4yi/zYF+wYHQgZwDLeJgEoJgDoQO5BzoSQ6aVBDsLimpAzkHQgdyDjTdocURhN4PjfQudSP2BPVTB5ruUBMIwujpStYPZsSeoH56l2yrLZrhUM4UBJhLhXpPqxF7gvpZP+iWOtAMh/NMQcDZetKYS82IPUH9ek+3rTBm3/cdMjoUI3gfiGC2ViP2BPUbc6luhTH7Jjj4N845ZHSoRuwJ6geztWyFMfumO3x6p51DRoeSlLHJYC51uN3hDQ=="),
        Drawing(
            mark: NotchMark(status: .finished, name: "medal", title: "Medal"),
            color: 0x4CD964, side: 14, milliseconds: 60, repeats: false, still: 23,
            order: [0, 1, 2, 3, 4, 5, 5, 6, 6, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
            packed: "1Y9BFQAhCESpaQ4KEIACG80CBLDALIo+3cPe5V9k5MB8IlUlh5n7IzRhysQDoDXTmRzXkhX8W0SG0bW2QMGgWI04aBZLhGC92nY79Np/6XK/1Qz4GMFS+cXFc+43M/nlbH3yAg=="),
        Drawing(
            mark: NotchMark(status: .finished, name: "tree", title: "Tree"),
            color: 0x4CD964, side: 14, milliseconds: 60, repeats: false, still: 29,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 17, 17, 18, 18, 17, 17, 18, 18, 17, 17, 17, 17],
            packed: "3dbdrYMwDAVgRu80DJAFvIAX8AIeIAu4cX7AaRKQqkC5lyeO+sD5rBi6LL+/RGzyYJN7mXvnXs5t9+laH9FapKoNDzJ89BSuEpnBe3qO4bO1t0F46+bDT7g3ZUIYtL7DYFtrTwGbPI4Mnk1tRLjX0LSmKrENnsgEBnIpsWcCwPR0VgLAep9B2yzj1mXYkg2QWnMKUAyshlw7CsBdamhb+6p1eaf0DTGKLgAXQ1hh3YBiiARYZxua81LPuhzzKkkxgAF1DRyOmBrclYbTydPQEHYVzQZshnDtBq4MCbHO3enzyVMnbQYwhvzCCUvsWUN8PikBzejVMOG91JyeevIybi35A1UZ9hAHHA2UQzBgWoe5huZ71Df0WvcNfGDAywyHG5CP1oFBdsN6bsDKcPDv4ktDboPXGfCPGvgXBvrnBn6i4VbEfMMb"),
        Drawing(
            mark: NotchMark(status: .finished, name: "check", title: "Check"),
            color: 0x4CD964, side: 14, milliseconds: 60, repeats: false, still: 13,
            order: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 12],
            packed: "7dSxDcAwDANB7z+oB9ACnybNA7bgdDQQdYQaXiGN8c9yOE7XGNinXFJvuIP0ydCRKteAItpWrgEZkIFcAzIgA7kGZEAGcg2rk0TnGmnYf5K3T6ahq125hqnaU7VnlOEB"),
    ]
}
