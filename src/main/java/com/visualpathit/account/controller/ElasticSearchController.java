package com.visualpathit.account.controller;

import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.visualpathit.account.model.User;
import com.visualpathit.account.service.UserService;
import com.visualpathit.account.utils.ElasticsearchUtil;

import co.elastic.clients.elasticsearch.ElasticsearchClient;
import co.elastic.clients.elasticsearch.core.DeleteResponse;
import co.elastic.clients.elasticsearch.core.GetResponse;
import co.elastic.clients.elasticsearch.core.IndexResponse;
import co.elastic.clients.elasticsearch.core.UpdateResponse;
import co.elastic.clients.transport.ElasticsearchTransport;

@Controller
public class ElasticSearchController {

    private static final String INDEX = "users";

    @Autowired
    private UserService userService;

    @RequestMapping(value = "/user/elasticsearch", method = RequestMethod.GET)
    public String insert(final Model model) throws IOException {
        List<User> users = userService.getList();

        try (ElasticsearchTransport transport = ElasticsearchUtil.openTransport()) {
            ElasticsearchClient client = ElasticsearchUtil.client(transport);
            for (User user : users) {
                Map<String, Object> doc = new LinkedHashMap<>();
                doc.put("name", user.getUsername());
                doc.put("DOB", user.getDateOfBirth());
                doc.put("fatherName", user.getFatherName());
                doc.put("motherName", user.getMotherName());
                doc.put("gender", user.getGender());
                doc.put("nationality", user.getNationality());
                doc.put("phoneNumber", user.getPhoneNumber());

                IndexResponse response = client.index(i -> i
                        .index(INDEX)
                        .id(String.valueOf(user.getId()))
                        .document(doc));
                System.out.println(response.result().jsonValue());
            }
        }

        model.addAttribute("result", "Users indexed successfully");
        return "elasticeSearchRes";
    }

    @RequestMapping(value = "/rest/users/view/{id}", method = RequestMethod.GET)
    public String view(@PathVariable("id") final String id, final Model model) throws IOException {
        try (ElasticsearchTransport transport = ElasticsearchUtil.openTransport()) {
            GetResponse<ObjectNode> response = ElasticsearchUtil.client(transport)
                    .get(g -> g.index(INDEX).id(id), ObjectNode.class);

            ObjectNode source = response.found() ? response.source() : null;
            if (source != null) {
                JsonNode name = source.get("name");
                model.addAttribute("result", name == null ? null : name.asText());
            } else {
                model.addAttribute("result", "User not found");
            }
        }

        return "elasticeSearchRes";
    }

    // POST so that a link or image tag cannot trigger it, and so CSRF protection applies.
    @RequestMapping(value = "/rest/users/update/{id}", method = RequestMethod.POST)
    public String update(@PathVariable("id") final String id, final Model model) throws IOException {
        try (ElasticsearchTransport transport = ElasticsearchUtil.openTransport()) {
            UpdateResponse<ObjectNode> response = ElasticsearchUtil.client(transport)
                    .update(u -> u.index(INDEX).id(id).doc(Map.of("gender", "male")), ObjectNode.class);

            String result = response.result().jsonValue();
            System.out.println(result);
            model.addAttribute("result", result);
        }

        return "elasticeSearchRes";
    }

    // POST so that a link or image tag cannot trigger it, and so CSRF protection applies.
    @RequestMapping(value = "/rest/users/delete/{id}", method = RequestMethod.POST)
    public String delete(@PathVariable("id") final String id, final Model model) throws IOException {
        try (ElasticsearchTransport transport = ElasticsearchUtil.openTransport()) {
            DeleteResponse response = ElasticsearchUtil.client(transport)
                    .delete(d -> d.index(INDEX).id(id));

            String result = response.result().jsonValue();
            System.out.println(result);
            model.addAttribute("result", result);
        }

        return "elasticeSearchRes";
    }
}
