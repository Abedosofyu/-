package com.qdoner.datarecept.aibox.config;

import com.qdoner.datarecept.aibox.websocket.AiboxWebSocketHandler;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;

@Configuration
@EnableWebSocket
public class AiboxWebSocketConfig implements WebSocketConfigurer {

    @Autowired
    private AiboxWebSocketHandler aiboxWebSocketHandler;

    @Override
    public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
        registry.addHandler(aiboxWebSocketHandler, "/aibox/ws", "/datarecept/aibox/ws")
                .setAllowedOrigins("*");
    }
}
