//
//  Use this file to import your target's public headers that you would like to expose to Swift.
//

#import <IOKit/IOMessage.h>

unsigned int systemWillSleep() {
    return kIOMessageSystemWillSleep;
}

unsigned int systemCanSleep() {
    return kIOMessageCanSystemSleep;
}

unsigned int willPowerOn() {
    return kIOMessageSystemWillPowerOn;
}


unsigned int hasPoweredOn() {
    return kIOMessageSystemHasPoweredOn;
}
