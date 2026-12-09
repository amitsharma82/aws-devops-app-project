package com.visualpathit.account.utils;

import org.apache.http.HttpHost;
import org.elasticsearch.client.RestClient;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import com.visualpathit.account.beans.Components;

import co.elastic.clients.elasticsearch.ElasticsearchClient;
import co.elastic.clients.json.jackson.JacksonJsonpMapper;
import co.elastic.clients.transport.ElasticsearchTransport;
import co.elastic.clients.transport.rest_client.RestClientTransport;

@Service
public class ElasticsearchUtil {

    private static Components object;

    @Autowired
    public void setComponents(Components object) {
        ElasticsearchUtil.object = object;
    }

    /**
     * Opens a new client. The caller must close the returned transport,
     * which also closes the underlying HTTP connection pool.
     */
    public static ElasticsearchTransport openTransport() {
        String elasticsearchHost = object.getElasticsearchHost();
        int elasticsearchPort = Integer.parseInt(object.getElasticsearchPort());

        RestClient restClient = RestClient.builder(
                new HttpHost(elasticsearchHost, elasticsearchPort, "http")).build();
        return new RestClientTransport(restClient, new JacksonJsonpMapper());
    }

    public static ElasticsearchClient client(ElasticsearchTransport transport) {
        return new ElasticsearchClient(transport);
    }
}
