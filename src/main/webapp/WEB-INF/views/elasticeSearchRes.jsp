
<%@ page language="java" contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>
    <%@ taglib prefix="spring" uri="http://www.springframework.org/tags" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<%@ taglib prefix="form" uri="http://www.springframework.org/tags/form" %>
<c:set var="contextPath" value="${pageContext.request.contextPath}"/>
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">
<html>
<head>
<meta http-equiv="Content-Type" content="text/html; charset=UTF-8">
<title>vp-elasticsearch</title>
</head>
<body>
<h1>Data  is <c:out value="${result}"/> into Elasticsearch</h1>
<h2>Verify the data</h2>
<ul>
    <li>Through the app: <a href="${contextPath}/rest/users/view/8">${contextPath}/rest/users/view/&lt;id&gt;</a> (user IDs 7&ndash;13)</li>
    <li>Directly in Elasticsearch: <a href="http://localhost:9200/users/_doc/8?pretty">http://localhost:9200/users/_doc/&lt;id&gt;?pretty</a></li>
    <li>All indexed users: <a href="http://localhost:9200/users/_search?pretty">http://localhost:9200/users/_search?pretty</a></li>
</ul>

</body>
</html>