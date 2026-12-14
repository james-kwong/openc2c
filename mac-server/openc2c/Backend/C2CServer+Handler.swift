//
//  C2CServer+Handler.swift
//  openc2c
//
//  Created by BB on 6/7/23.
//

import Foundation
import NIO

extension C2CServer {
    class Handler: ChannelInboundHandler {
        // MARK: Typealiases
        
        // We process C2CPacket's
        typealias InboundIn = C2CPacket
        
        // We don't forward data to anyone
        // typealias InboundOut = Never
        
        // No OutboundIn; Data is never written to us in this manner
        // typealias OutboundIn = Never
        
        // We write bytes to connected Channels
        // We don't write C2CPacket's because the overhead is large and its trivial
        typealias OutboundOut = ByteBuffer
        
        // MARK: Properties
        
        private let channelsQueue = DispatchQueue(label: "com.yc.openc2c.C2CServer.Handler.channelsQueue")
        private var channels = [Channel]()
        
        weak var delegate: C2CServerDelegate?
        
        // MARK: ChannelInboundHandler implementation
        
        func channelActive(context: ChannelHandlerContext) {
            // ChannelHandlerContext is not thread safe; copy out context.channel (Channel's are thread safe)
            let channel = context.channel
            
            delegate?.clientConnected(channel)
            
            channelsQueue.async {
                self.channels.append(channel)
            }
        }
        
        func channelInactive(context: ChannelHandlerContext) {
            // ChannelHandlerContext is not thread safe; copy out context.channel (Channel's are thread safe)
            let channel = context.channel
            
            delegate?.clientDisconnected(channel)
            
            channelsQueue.async {
                guard let index = self.channels.firstIndex(where: { $0 === channel }) else {
                    return
                }
                
                self.channels.remove(at: index)
            }
        }
        
        func channelRead(context: ChannelHandlerContext, data: NIOAny) {
            let read = self.unwrapInboundIn(data)
            
            delegate?.readPacket(read)
        }
        
        // MARK: Interacting with channels
        
        // TODO: Investigate how using channelsQueue.async affects performance V.S channelsQueue.sync
        // This is because of ByteBuffer's Copy-On-Write nature, but I believe that channel.(write/flush/writeAndFlush) all operate asynchronously, so there wouldn't really be a point to use channelsQueue.async V.S sync.
        // I think using sync would mean that the caller would be blocked for a small amount of time (aquiring access + writing buffer asynchronously)
        // Using async means the caller is never blocked, but it slightly increases chance of ByteBuffer COW copy.
        // However, even if we use plain channel.write(buffer, promise:), it still runs asynchronously, and if the caller mutates the ByteBuffer while channel.write() is running and holding a reference to the buffer, than the caller's mutation will still trigger a copy (on the callers side).
        // Using async **barely** increases the likelyhood of a copy.
        
        func write(packet: C2CPacket) {
            let buffer = packet.combinedData
            
            channelsQueue.async {
                for channel in self.channels {
                    channel.write(buffer, promise: nil)
                }
            }
        }
        
        func flush() {
            channelsQueue.async {
                for channel in self.channels {
                    channel.flush()
                }
            }
        }
        
        func writeAndFlush(packet: C2CPacket) {
            let buffer = packet.combinedData
            
            channelsQueue.async {
                for channel in self.channels {
                    channel.writeAndFlush(buffer, promise: nil)
                }
            }
        }
    }
}
