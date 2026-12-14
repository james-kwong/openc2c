//
//  C2CServer.swift
//  openc2c
//
//  Created by BB on 6/7/23.
//

import Foundation
import NIO

class C2CServer {
    private let handler: Handler
    private let group: MultiThreadedEventLoopGroup
    private let bootstrap: ServerBootstrap
    
    private var channel: Channel?
    
    weak var delegate: C2CServerDelegate? {
        get {
            handler.delegate
        }
        set {
            handler.delegate = newValue
        }
    }
    
    init(numberOfThreads: Int, maximumPendingConnections backlog: Int32) {
        // Other ChannelOptions:
        // socketOption(.so_keepalive), true == send keep alive packets
        // tcpOption(.tcp_nodelay), true == turns on tcp optimization? (Check if it's tcpOption or socketOption)
        
        let handler = Handler()
        let group = MultiThreadedEventLoopGroup(numberOfThreads: numberOfThreads)
        let bootstrap = ServerBootstrap(group: group)
        
            // Add server options
            .serverChannelOption(ChannelOptions.backlog, value: backlog)
            .serverChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .serverChannelOption(ChannelOptions.tcpOption(.tcp_nodelay), value: 1)
        
            // Add handlers for the accepted channels
            .childChannelInitializer { channel in
                channel.pipeline.addHandlers([
                    ByteToMessageHandler(C2CPacketDecoder()),
                    handler
                ])
            }
        
            // Add client options
            .childChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .childChannelOption(ChannelOptions.tcpOption(.tcp_nodelay), value: 1)
        
        self.handler = handler
        self.group = group
        self.bootstrap = bootstrap
    }
    
    /// It is invalid to deinitialize a C2CServer without first calling shutdown()
    deinit {
//        try? group.syncShutdownGracefully()
    }
    
    func bind(host: String, port: Int) async throws -> SocketAddress? {
        precondition(self.channel == nil, "Cannot bind to a server twice")
        
        let channel = try await bootstrap.bind(host: host, port: port).get()
        self.channel = channel
        
        return channel.localAddress
    }
    
//    func close() async throws {
//        guard let channel else {
//            preconditionFailure("Cannot close a un-binded channel")
//        }
//
//        try await channel.close(mode: .all)
//        try await channel.closeFuture.get()
//    }
    
    func shutdown() async throws {
        try await group.shutdownGracefully()
    }
    
    func write(packet: C2CPacket) {
        handler.write(packet: packet)
    }
    
    func flush() {
        handler.flush()
    }
    
    func writeAndFlush(packet: C2CPacket) {
        handler.writeAndFlush(packet: packet)
    }
}
